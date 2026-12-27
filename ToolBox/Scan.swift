import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import SwiftUI
import UIKit
import Vision

// MARK: - 滤镜

enum ScanFilter: String, CaseIterable, Identifiable {
    case original, enhance, grayscale, blackWhite

    var id: String { rawValue }

    var label: String {
        switch self {
        case .original: return "原图"
        case .enhance: return "增强"
        case .grayscale: return "灰度"
        case .blackWhite: return "黑白"
        }
    }
}

// MARK: - 处理引擎

enum ScanEngine {
    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    static func defaultCorners() -> [CGPoint] {
        [CGPoint(x: 0.04, y: 0.04),
         CGPoint(x: 0.96, y: 0.04),
         CGPoint(x: 0.96, y: 0.96),
         CGPoint(x: 0.04, y: 0.96)]
    }

    /// 用 Vision 找文档四角，返回归一化坐标（原点左上、y 向下）
    static func detectCorners(in image: UIImage) -> [CGPoint] {
        guard let cg = image.cgImage else { return defaultCorners() }

        let request = VNDetectRectanglesRequest()
        request.maximumObservations = 1
        request.minimumConfidence = 0.45
        request.minimumSize = 0.15
        request.quadratureTolerance = 35
        request.minimumAspectRatio = 0.2

        let handler = VNImageRequestHandler(cgImage: cg,
                                            orientation: orientation(for: image.imageOrientation),
                                            options: [:])
        do {
            try handler.perform([request])
        } catch {
            return defaultCorners()
        }

        guard let rect = request.results?.first else { return defaultCorners() }
        let tl = rect.topLeft
        let tr = rect.topRight
        let br = rect.bottomRight
        let bl = rect.bottomLeft
        return [CGPoint(x: tl.x, y: 1 - tl.y),
                CGPoint(x: tr.x, y: 1 - tr.y),
                CGPoint(x: br.x, y: 1 - br.y),
                CGPoint(x: bl.x, y: 1 - bl.y)]
    }

    /// 透视拉正 + 套滤镜
    static func process(_ image: UIImage, corners: [CGPoint], filter: ScanFilter) -> UIImage? {
        guard corners.count == 4 else { return image }
        guard let source = downscaled(image, maxSide: 2400),
              let ci = CIImage(image: source) else { return image }

        let extent = ci.extent
        // 归一化（左上原点）转成 CoreImage 像素坐标（左下原点）
        let quad = corners.map { point -> CGPoint in
            CGPoint(x: extent.minX + point.x * extent.width,
                    y: extent.minY + (1 - point.y) * extent.height)
        }

        let corrector = CIFilter.perspectiveCorrection()
        corrector.inputImage = ci
        corrector.topLeft = quad[0]
        corrector.topRight = quad[1]
        corrector.bottomRight = quad[2]
        corrector.bottomLeft = quad[3]

        guard let corrected = corrector.outputImage else { return image }
        let styled = apply(filter, to: corrected)
        guard let cg = context.createCGImage(styled, from: styled.extent) else { return image }
        return UIImage(cgImage: cg)
    }

    private static func apply(_ filter: ScanFilter, to image: CIImage) -> CIImage {
        switch filter {
        case .original:
            return image

        case .enhance:
            let controls = CIFilter.colorControls()
            controls.inputImage = image
            controls.contrast = 1.16
            controls.brightness = 0.02
            controls.saturation = 1.04
            return controls.outputImage ?? image

        case .grayscale:
            let mono = CIFilter.photoEffectMono()
            mono.inputImage = image
            let controls = CIFilter.colorControls()
            controls.inputImage = mono.outputImage
            controls.contrast = 1.1
            controls.brightness = 0.02
            return controls.outputImage ?? image

        case .blackWhite:
            let mono = CIFilter.photoEffectMono()
            mono.inputImage = image
            let controls = CIFilter.colorControls()
            controls.inputImage = mono.outputImage
            controls.contrast = 1.9
            controls.brightness = 0.06
            return controls.outputImage ?? image
        }
    }

    private static func downscaled(_ image: UIImage, maxSide: CGFloat) -> UIImage? {
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { return image }
        guard longest > maxSide else { return image }
        let scale = maxSide / longest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    static func orientation(for orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}

// MARK: - 相机

struct CameraPicker: UIViewControllerRepresentable {
    let onCapture: (UIImage) -> Void

    static var isAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onCapture: onCapture) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onCapture: (UIImage) -> Void

        init(onCapture: @escaping (UIImage) -> Void) {
            self.onCapture = onCapture
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onCapture(image)
            }
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}
