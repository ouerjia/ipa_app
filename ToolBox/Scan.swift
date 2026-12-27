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

    /// 传给 C 内核的编号
    var code: Int32 {
        switch self {
        case .original: return 0
        case .enhance: return 1
        case .grayscale: return 2
        case .blackWhite: return 3
        }
    }
}

// MARK: - 微调参数（与网页版同一套区间）
//
// 亮度 / 对比度 -50…50；去阴影 / 纸白 / 锐化 0…100；饱和度 -100…100。

struct ScanAdjust: Equatable {
    var brightness: Double = 0
    var contrast: Double = 0
    var shadow: Double = 0
    var whiten: Double = 0
    var sharpen: Double = 0
    var saturation: Double = 0

    static let neutral = ScanAdjust()

    var isNeutral: Bool { self == ScanAdjust.neutral }

    var hasLook: Bool {
        brightness != 0 || contrast != 0 || shadow != 0
            || whiten != 0 || sharpen != 0 || saturation != 0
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

    /// 完整渲染：透视拉正 → 像素内核（滤镜 + 微调）→ 旋转 / 翻转
    static func render(source: UIImage,
                       corners: [CGPoint],
                       filter: ScanFilter,
                       adjust: ScanAdjust,
                       quarterTurns: Int,
                       flipped: Bool,
                       maxSide: CGFloat) -> UIImage? {
        guard let warped = warp(source, corners: corners, maxSide: maxSide) else { return nil }
        let looked = applyLook(warped, filter: filter, adjust: adjust) ?? warped
        return oriented(looked, quarterTurns: quarterTurns, flipped: flipped)
    }

    /// 透视拉正（不含调色）
    static func warp(_ image: UIImage, corners: [CGPoint], maxSide: CGFloat) -> UIImage? {
        guard corners.count == 4 else { return image }
        guard let source = downscaled(image, maxSide: maxSide),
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
        guard let cg = context.createCGImage(corrected, from: corrected.extent) else { return image }
        return UIImage(cgImage: cg)
    }

    /// 滤镜 + 微调：交给 C 内核逐像素处理，避免在 Swift 里逐点循环
    static func applyLook(_ image: UIImage, filter: ScanFilter, adjust: ScanAdjust) -> UIImage? {
        let untouched = filter == .original && adjust.isNeutral
        if untouched { return image }

        guard let cg = image.cgImage else { return nil }
        let width = cg.width
        let height = cg.height
        guard width > 0, height > 0 else { return nil }

        let bytesPerRow = width * 4
        guard let ctx = CGContext(data: nil,
                                  width: width,
                                  height: height,
                                  bitsPerComponent: 8,
                                  bytesPerRow: bytesPerRow,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            return nil
        }

        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = ctx.data else { return nil }

        let buffer = data.bindMemory(to: UInt8.self, capacity: bytesPerRow * height)
        scan_apply_look(buffer,
                        Int32(width),
                        Int32(height),
                        filter.code,
                        Float(adjust.brightness),
                        Float(adjust.contrast),
                        Float(adjust.shadow),
                        Float(adjust.whiten),
                        Float(adjust.sharpen),
                        Float(adjust.saturation))

        guard let out = ctx.makeImage() else { return nil }
        return UIImage(cgImage: out, scale: image.scale, orientation: image.imageOrientation)
    }

    /// 顺时针旋转 quarterTurns × 90°，再按需左右翻转
    static func oriented(_ image: UIImage, quarterTurns: Int, flipped: Bool) -> UIImage {
        let turns = ((quarterTurns % 4) + 4) % 4
        if turns == 0 && !flipped { return image }

        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        let swap = turns % 2 == 1
        let outSize = swap ? CGSize(width: size.height, height: size.width) : size

        let renderer = UIGraphicsImageRenderer(size: outSize)
        return renderer.image { context in
            let cg = context.cgContext
            cg.translateBy(x: outSize.width / 2, y: outSize.height / 2)
            if turns != 0 {
                cg.rotate(by: CGFloat(turns) * .pi / 2)
            }
            if flipped {
                cg.scaleBy(x: -1, y: 1)
            }
            cg.translateBy(x: -size.width / 2, y: -size.height / 2)
            image.draw(in: CGRect(origin: .zero, size: size))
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
