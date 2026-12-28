import SwiftUI
import UIKit
import WebKit

/// 扫描编辑器宿主：界面与图像处理全部由 Scanner.html 里的 JS 完成，
/// Swift 负责装容器、把页库存到沙盒（ScanStore）、接导出并出 PDF。
struct ScanWebView: UIViewRepresentable {
    var store: ScanStore
    var webRef: ScanWebRef
    var onPick: () -> Void
    var onExport: ([UIImage], String) -> Void
    var onToast: (String) -> Void

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "scan")
        config.allowsInlineMediaPlayback = true

        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsBackForwardNavigationGestures = false
        web.navigationDelegate = context.coordinator

        webRef.web = web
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

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        private let parent: ScanWebView
        weak var webView: WKWebView?

        init(_ parent: ScanWebView) {
            self.parent = parent
        }

        // MARK: 页面加载完成后回灌存档

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            restore(into: webView)
        }

        private func restore(into webView: WKWebView) {
            let pages = parent.store.storedPages()
            guard !pages.isEmpty else { return }
            for (index, page) in pages.enumerated() {
                guard let data = try? Data(contentsOf: page.url) else { continue }
                let payload: [String: Any] = [
                    "id": page.id,
                    "order": index,
                    "settings": page.settings,
                    "source": "data:image/jpeg;base64," + data.base64EncodedString()
                ]
                guard let json = try? JSONSerialization.data(withJSONObject: payload),
                      let text = String(data: json, encoding: .utf8) else { continue }
                webView.evaluateJavaScript("window.__scanRestore(\(text))", completionHandler: nil)
            }
        }

        // MARK: 来自网页的消息

        func userContentController(_ controller: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let type = body["type"] as? String else { return }

            switch type {
            case "pick":
                parent.onPick()

            case "export":
                let raw = body["images"] as? [String] ?? []
                let name = body["name"] as? String ?? "扫描件"
                let images = raw.compactMap { decode($0) }
                guard !images.isEmpty else {
                    parent.onToast("这几页渲染失败，重试一次")
                    return
                }
                parent.onExport(images, name)

            case "persist":
                guard let id = body["id"] as? String,
                      let settings = body["settings"] as? String else { return }
                let image = (body["source"] as? String).flatMap { decode($0) }
                if let issue = parent.store.save(id: id,
                                                 settings: settings,
                                                 imageData: image?.jpegData(compressionQuality: 0.86)) {
                    parent.onToast(issue)
                }

            case "delete":
                if let id = body["id"] as? String,
                   let issue = parent.store.delete(id: id) {
                    parent.onToast(issue)
                }

            case "order":
                if let ids = body["ids"] as? [String],
                   let issue = parent.store.reorder(ids: ids) {
                    parent.onToast(issue)
                }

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
