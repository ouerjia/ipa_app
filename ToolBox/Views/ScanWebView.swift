import SwiftUI
import UIKit
import WebKit

/// 扫描编辑器宿主：界面与图像处理全部由 Scanner.html 里的 JS 完成，
/// Swift 只负责装容器、接导出事件、出 PDF。
struct ScanWebView: UIViewRepresentable {
    var onExport: ([UIImage], String) -> Void
    var onToast: (String) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "scan")
        config.allowsInlineMediaPlayback = true
        config.suppressesIncrementalRendering = false

        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsBackForwardNavigationGestures = false

        if let url = Self.scannerURL() {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        context.coordinator.webView = web
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    static func scannerURL() -> URL? {
        if let url = Bundle.main.url(forResource: "Scanner", withExtension: "html") {
            return url
        }
        return Bundle.main.url(forResource: "Scanner", withExtension: "html", subdirectory: "ToolBox")
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        private let parent: ScanWebView
        weak var webView: WKWebView?

        init(_ parent: ScanWebView) {
            self.parent = parent
        }

        func userContentController(_ controller: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let type = body["type"] as? String else { return }

            switch type {
            case "export":
                let raw = body["images"] as? [String] ?? []
                let name = body["name"] as? String ?? "扫描件"
                let images = raw.compactMap { decode($0) }
                guard !images.isEmpty else {
                    parent.onToast("这几页渲染失败，重试一次")
                    return
                }
                parent.onExport(images, name)

            case "toast":
                parent.onToast(body["text"] as? String ?? "")

            default:
                break
            }
        }

        private func decode(_ dataURL: String) -> UIImage? {
            guard let comma = dataURL.firstIndex(of: ",") else { return nil }
            let base64 = String(dataURL[dataURL.index(after: comma)...])
            guard let data = Data(base64Encoded: base64, options: .ignoreUnknownCharacters) else {
                return nil
            }
            return UIImage(data: data)
        }
    }
}
