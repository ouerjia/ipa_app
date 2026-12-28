import SwiftUI
import UIKit
import PhotosUI
import WebKit

/// 持有当前 WKWebView 的弱引用，方便原生层把拍好/选好的照片回灌给网页
final class ScanWebRef: ObservableObject {
    weak var web: WKWebView?

    /// 把 UIImage 校正方向、压到 1800 px 以内，再以 dataURL 交给网页
    func send(_ images: [UIImage]) {
        guard let web else { return }
        for image in images {
            guard let data = ScanImage.jpeg(image) else { continue }
            let base64 = data.base64EncodedString()
            web.evaluateJavaScript("window.__scanAdd('data:image/jpeg;base64,\(base64)')",
                                   completionHandler: nil)
        }
    }
}

enum ScanImage {
    static func jpeg(_ image: UIImage, maxSide: CGFloat = 1800, quality: CGFloat = 0.86) -> Data? {
        let w = image.size.width
        let h = image.size.height
        guard w > 0, h > 0 else { return nil }
        let k = min(1, maxSide / max(w, h))
        let size = CGSize(width: max(1, (w * k).rounded()), height: max(1, (h * k).rounded()))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return rendered.jpegData(compressionQuality: quality)
    }
}

/// 系统相机。关不关面板由调用方的 activeSheet 控制，这里只回传结果
struct CameraPicker: UIViewControllerRepresentable {
    var onImages: ([UIImage]) -> Void
    var onCancel: () -> Void
    var onError: (String) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            picker.sourceType = .camera
        } else {
            picker.sourceType = .photoLibrary
            picker.mediaTypes = ["public.image"]
            let hint = "这台设备没有可用的相机，改成从相册选了"
            DispatchQueue.main.async { onError(hint) }
        }
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.onImages([image])
            } else {
                parent.onCancel()
            }
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.onCancel()
        }
    }
}

/// 相册多选（PHPicker 不需要相册权限弹窗）
struct LibraryPicker: UIViewControllerRepresentable {
    var onImages: ([UIImage]) -> Void
    var onCancel: () -> Void
    var onError: (String) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 0
        config.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let parent: LibraryPicker

        init(_ parent: LibraryPicker) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            guard !results.isEmpty else {
                parent.onCancel()
                return
            }

            let group = DispatchGroup()
            let lock = NSLock()
            var slots = [UIImage?](repeating: nil, count: results.count)
            var failure: String?

            for (index, result) in results.enumerated() {
                guard result.itemProvider.canLoadObject(ofClass: UIImage.self) else {
                    lock.lock()
                    failure = failure ?? "选的照片格式不支持（比如 iCloud 里还没下载完的 HEIC）"
                    lock.unlock()
                    continue
                }
                group.enter()
                result.itemProvider.loadObject(ofClass: UIImage.self) { object, error in
                    lock.lock()
                    if let image = object as? UIImage {
                        slots[index] = image
                    } else if failure == nil {
                        failure = error?.localizedDescription ?? "这张照片读不出来"
                    }
                    lock.unlock()
                    group.leave()
                }
            }

            group.notify(queue: .main) {
                let images = slots.compactMap { $0 }
                let missing = slots.count - images.count
                if !images.isEmpty {
                    if missing > 0 {
                        self.parent.onError("有 \(missing) 张照片没读到：\(failure ?? "格式不支持")")
                    }
                    self.parent.onImages(images)
                } else if missing > 0 {
                    self.parent.onError("照片都没读出来：\(failure ?? "格式不支持")")
                    self.parent.onCancel()
                } else {
                    self.parent.onCancel()
                }
            }
        }
    }
}
