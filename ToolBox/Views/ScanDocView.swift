import SwiftUI
import UIKit

/// 证件扫描：编辑界面与像素处理全部在 Scanner.html（JS + Canvas）里完成，
/// 原生层只做容器、PDF 生成、预览 / 重命名 / 分享。
enum ScanSheet: String, Identifiable {
    case camera, library, result
    var id: String { rawValue }
}

struct ScanDocView: View {
    @State private var result: PdfResult?
    @State private var fileName = ""
    @State private var quality: Double = 0.8
    @State private var activeSheet: ScanSheet?
    @State private var exportURL: URL?
    @State private var busy = false
    @State private var tip: String?
    @State private var errorText: String?
    @State private var lastImages: [UIImage] = []
    @StateObject private var webRef = ScanWebRef()
    @State private var askSource = false
    @State private var jobToken = UUID()

    private let store = ScanStore.shared

    private var exportBinding: Binding<ExportTarget?> {
        Binding(
            get: { exportURL.map { ExportTarget(url: $0) } },
            set: { exportURL = $0?.url }
        )
    }

    var body: some View {
        ScanWebView(store: store,
                    webRef: webRef,
                    onPick: { askSource = true },
                    onExport: handleExport,
                    onToast: showTip)
            .ignoresSafeArea(.container, edges: .bottom)
            .background(T.page)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .overlay(alignment: .bottom) { toastBar }
            .overlay { busyOverlay }
            .confirmationDialog("添加照片", isPresented: $askSource, titleVisibility: .visible) {
                Button("拍照") { activeSheet = .camera }
                Button("从相册选择") { activeSheet = .library }
                Button("取消", role: .cancel) {}
            } message: {
                Text("拍一张，或从相册里选已经拍好的")
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .camera:
                    CameraPicker(
                        onImages: { images in
                            activeSheet = nil
                            webRef.send(images)
                        },
                        onCancel: { activeSheet = nil },
                        onError: { message in showTip(message) }
                    )
                case .library:
                    LibraryPicker(
                        onImages: { images in
                            activeSheet = nil
                            webRef.send(images)
                        },
                        onCancel: { activeSheet = nil },
                        onError: { message in showTip(message) }
                    )
                case .result:
                    resultSheet
                }
            }
            .onDisappear {
                jobToken = UUID()
                busy = false
            }
    }

    // MARK: 轻提示

    private var toastBar: some View {
        Group {
            if let text = tip ?? errorText {
                Text(text)
                    .font(.system(size: 12))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(.black.opacity(0.72), in: Capsule())
                    .padding(.bottom, 16)
                    .transition(.opacity)
                    .onTapGesture { tip = nil; errorText = nil }
            }
        }
    }

    private var busyOverlay: some View {
        Group {
            if busy {
                ZStack {
                    Color.black.opacity(0.45).ignoresSafeArea()
                    HStack(spacing: 10) {
                        ProgressView().tint(.white)
                        Text("正在生成 PDF…").font(.system(size: 13)).foregroundStyle(.white)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    private func showTip(_ text: String) {
        guard !text.isEmpty else { return }
        tip = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            if tip == text { tip = nil }
        }
    }

    // MARK: 导出

    private func handleExport(_ images: [UIImage], name: String) {
        lastImages = images
        fileName = PdfMaker.sanitize(name)
        errorText = nil
        build(images: images)
    }

    private func build(images: [UIImage]) {
        guard !images.isEmpty, !busy else { return }
        busy = true
        let name = PdfMaker.sanitize(fileName.isEmpty ? "扫描件" : fileName)
        let quality = quality
        let token = UUID()
        jobToken = token
        DispatchQueue.global(qos: .userInitiated).async {
            var outcome: Result<URL, Error>
            do {
                outcome = .success(try PdfMaker.make(images: images,
                                                     options: PdfOptions(pageSize: .a4Portrait,
                                                                         margin: 16,
                                                                         quality: quality),
                                                     fileName: name))
            } catch {
                outcome = .failure(error)
            }
            DispatchQueue.main.async {
                guard jobToken == token else { return }
                busy = false
                switch outcome {
                case .success(let url):
                    result = PdfResult(url: url, pages: images.count)
                    activeSheet = .result
                case .failure(let error):
                    errorText = "PDF 没生成出来：\(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: 结果面板

    private var resultSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let result {
                        PDFPreview(url: result.url)
                            .frame(height: 380)
                            .background(Color(uiColor: .tertiarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        Text("\(result.pages) 页 · \(result.sizeKB) KB")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("文件名")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 6) {
                            TextField("扫描件", text: $fileName)
                                .textFieldStyle(.plain)
                                .font(.system(size: 14))
                                .padding(.horizontal, 12)
                                .frame(height: 40)
                                .background(Color(uiColor: .tertiarySystemFill),
                                            in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            Text(".pdf")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    HStack {
                        Text("清晰度").font(.system(size: 12)).foregroundStyle(.secondary)
                        Spacer()
                        Text(quality > 0.85 ? "高清" : (quality < 0.5 ? "省空间" : "均衡"))
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                    Slider(value: $quality, in: 0.3...1, step: 0.05)

                    HStack(spacing: 8) {
                        GhostButton("重命名") { applyName() }
                        GhostButton("重新生成") {
                            if !lastImages.isEmpty { build(images: lastImages) }
                        }
                    }

                    if let result {
                        HStack(spacing: 8) {
                            ShareLink(item: result.url) {
                                Text("分享")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(T.accent,
                                                in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            Button {
                                exportURL = result.url
                            } label: {
                                Text("存到「文件」")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(T.accent)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                                    .background(T.accent.opacity(0.1),
                                                in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if let tip {
                        Text(tip).font(.system(size: 12)).foregroundStyle(T.strong)
                    }

                    Text("在编辑页里可以继续改边框、滤镜、旋转与微调，改完再导出一次即可。")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .padding(16)
            }
            .background(T.page)
            .navigationTitle("扫描结果")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { activeSheet = nil }
                }
            }
            .sheet(item: exportBinding) { target in
                DocumentExporter(url: target.url).ignoresSafeArea()
            }
        }
    }

    private func applyName() {
        guard var current = result else { return }
        let target = current.url.deletingLastPathComponent()
            .appendingPathComponent(PdfMaker.sanitize(fileName) + ".pdf")
        if target.standardizedFileURL == current.url.standardizedFileURL {
            tip = "名称没有变化"
            return
        }
        if FileManager.default.fileExists(atPath: target.path) {
            tip = "已经有同名文件了，换个名字再试"
            return
        }
        do {
            try FileManager.default.moveItem(at: current.url, to: target)
            current.url = target
            result = current
            fileName = target.deletingPathExtension().lastPathComponent
            tip = "已重命名为 \(target.lastPathComponent)"
        } catch {
            tip = "重命名失败：\(error.localizedDescription)"
        }
    }
}
