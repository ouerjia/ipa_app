import PDFKit
import SwiftUI
import UIKit

// MARK: - 纸张与参数

enum PageSize: String, CaseIterable, Identifiable {
    case a4Portrait, a4Landscape, original

    var id: String { rawValue }

    var label: String {
        switch self {
        case .a4Portrait: return "A4 竖"
        case .a4Landscape: return "A4 横"
        case .original: return "按原图"
        }
    }

    var dimensions: CGSize? {
        switch self {
        case .a4Portrait: return CGSize(width: 595, height: 842)
        case .a4Landscape: return CGSize(width: 842, height: 595)
        case .original: return nil
        }
    }
}

struct PdfOptions {
    var pageSize: PageSize = .a4Portrait
    var margin: CGFloat = 24
    var quality: CGFloat = 0.8
}

enum PdfMakerError: LocalizedError {
    case empty

    var errorDescription: String? {
        switch self {
        case .empty: return "至少需要一张图片"
        }
    }
}

// MARK: - 生成

enum PdfMaker {
    static func make(images: [UIImage], options: PdfOptions, fileName: String) throws -> URL {
        guard !images.isEmpty else { throw PdfMakerError.empty }

        let prepared = images.map { compressed($0, quality: options.quality) }
        let firstPage = options.pageSize.dimensions ?? originalPage(for: prepared[0])
        let name = sanitize(fileName)

        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: name,
            kCGPDFContextCreator as String: "随身工具"
        ]

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: firstPage),
                                            format: format)
        let data = renderer.pdfData { context in
            for image in prepared {
                let page = options.pageSize.dimensions ?? originalPage(for: image)
                let bounds = CGRect(origin: .zero, size: page)
                context.beginPage(withBounds: bounds, pageInfo: [:])

                let area = bounds.insetBy(dx: options.margin, dy: options.margin)
                let target = fit(size: image.size, in: area)
                image.draw(in: target)
            }
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name + ".pdf")
        try? FileManager.default.removeItem(at: url)
        try data.write(to: url)
        return url
    }

    static func sanitize(_ raw: String) -> String {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.lowercased().hasSuffix(".pdf") {
            name = String(name.dropLast(4))
        }
        let banned = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        name = name.components(separatedBy: banned).joined(separator: "-")
        name = name.replacingOccurrences(of: "\n", with: " ")
        if name.isEmpty {
            let f = DateFormatter()
            f.dateFormat = "yyyyMMdd-HHmm"
            name = "扫描件-" + f.string(from: Date())
        }
        return String(name.prefix(60))
    }

    private static func fit(size: CGSize, in area: CGRect) -> CGRect {
        guard size.width > 0, size.height > 0, area.width > 0, area.height > 0 else { return area }
        let scale = min(area.width / size.width, area.height / size.height)
        let w = size.width * scale
        let h = size.height * scale
        return CGRect(x: area.midX - w / 2, y: area.midY - h / 2, width: w, height: h)
    }

    private static func originalPage(for image: UIImage) -> CGSize {
        let maxSide: CGFloat = 842
        let longest = max(image.size.width, image.size.height)
        guard longest > 0 else { return CGSize(width: 595, height: 842) }
        let scale = min(1, maxSide / longest)
        return CGSize(width: image.size.width * scale, height: image.size.height * scale)
    }

    /// 按质量档位限制像素并重新压成 JPEG，控制 PDF 体积
    private static func compressed(_ image: UIImage, quality: CGFloat) -> UIImage {
        let q = max(0.2, min(1, quality))
        let maxSide = 900 + q * 1700
        let longest = max(image.size.width, image.size.height)
        let scale = longest > maxSide ? maxSide / longest : 1
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let scaled = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        guard let data = scaled.jpegData(compressionQuality: q),
              let result = UIImage(data: data) else { return scaled }
        return result
    }
}

extension UIImage {
    func rotatedPage(clockwise: Bool) -> UIImage {
        let size = CGSize(width: self.size.height, height: self.size.width)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let ctx = context.cgContext
            ctx.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.rotate(by: CGFloat.pi / 2 * (clockwise ? 1 : -1))
            draw(in: CGRect(x: -self.size.width / 2,
                            y: -self.size.height / 2,
                            width: self.size.width,
                            height: self.size.height))
        }
    }

    func mirroredPage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: self.size)
        return renderer.image { context in
            let ctx = context.cgContext
            ctx.translateBy(x: self.size.width, y: 0)
            ctx.scaleBy(x: -1, y: 1)
            draw(in: CGRect(origin: .zero, size: self.size))
        }
    }
}

// MARK: - 预览与导出

struct PDFPreview: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .clear
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document?.documentURL != url {
            view.document = PDFDocument(url: url)
        }
    }
}

struct DocumentExporter: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
        picker.shouldShowFileExtensions = true
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}
}
