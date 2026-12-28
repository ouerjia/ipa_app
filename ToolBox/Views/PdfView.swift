import PhotosUI
import SwiftUI

struct PdfPageItem: Identifiable {
    let id = UUID()
    var image: UIImage
}

struct PdfResult {
    var url: URL
    var pages: Int

    var sizeKB: Int {
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let bytes = (attrs?[.size] as? Int) ?? 0
        return bytes / 1024
    }
}

struct PdfView: View {
    @EnvironmentObject private var settings: SettingsStore

    @State private var picked: [PhotosPickerItem] = []
    @State private var pages: [PdfPageItem] = []
    @State private var pageSize: PageSize = .a4Portrait
    @State private var margin: Double = 24
    @State private var quality: Double = 0.8
    @State private var fileName = ""
    @State private var result: PdfResult?
    @State private var busy = false
    @State private var errorText: String?
    @State private var tip: String?
    @State private var exportURL: URL?
    @State private var jobToken = UUID()

    private let columns = [GridItem(.flexible(), spacing: 10),
                           GridItem(.flexible(), spacing: 10),
                           GridItem(.flexible(), spacing: 10)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: M.gap) {
                pagesSection
                if !pages.isEmpty {
                    settingSection
                    actionSection
                }
                if let result {
                    resultSection(result)
                }
                if let errorText {
                    Text(errorText)
                        .font(.system(size: 12))
                        .foregroundStyle(T.weak)
                        .padding(.horizontal, 2)
                }
            }
            .padding(.horizontal, M.screen)
            .padding(.top, 6)
            .padding(.bottom, 30)
        }
        .background(T.page)
        .navigationTitle("转 PDF")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            Task { await importPicked(items) }
        }
        .sheet(item: Binding(
            get: { exportURL.map { ExportTarget(url: $0) } },
            set: { exportURL = $0?.url }
        )) { target in
            DocumentExporter(url: target.url)
                .ignoresSafeArea()
        }
        .onDisappear {
            jobToken = UUID()
            busy = false
        }
    }

    // MARK: 图片与排序

    private var pagesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("图片", trailing: pages.isEmpty ? nil : "\(pages.count) 页")
                Spacer(minLength: 8)
                if !pages.isEmpty {
                    Button("清空") {
                        pages = []
                        result = nil
                        fileName = ""
                        tip = nil
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
            }

            if pages.isEmpty {
                PhotosPicker(selection: $picked, maxSelectionCount: 40,
                             matching: .images, photoLibrary: .shared()) {
                    VStack(spacing: 8) {
                        Image(systemName: "doc.badge.plus")
                            .font(.system(size: 24))
                            .foregroundStyle(T.accent)
                        Text("选择图片，合成一份 PDF")
                            .font(.system(size: 14, weight: .medium))
                        Text("支持多选、旋转校正、调顺序")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 34)
                    .background(T.card, in: RoundedRectangle(cornerRadius: M.cardRadius, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                        ThumbTile(index: index,
                                  page: page,
                                  canMoveUp: index > 0,
                                  canMoveDown: index < pages.count - 1,
                                  actions: actions(for: index))
                    }

                    PhotosPicker(selection: $picked, maxSelectionCount: 40,
                                 matching: .images, photoLibrary: .shared()) {
                        VStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(T.accent)
                            Text("添加")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .aspectRatio(3.0 / 4.0, contentMode: .fit)
                        .background(Color(uiColor: .tertiarySystemFill),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Text("点缩略图右下角「···」可以旋转、翻转、调顺序或删除。")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 2)
            }
        }
    }

    private func actions(for index: Int) -> ThumbActions {
        ThumbActions(
            up: index > 0 ? { swap(index, index - 1) } : nil,
            down: index < pages.count - 1 ? { swap(index, index + 1) } : nil,
            clockwise: { transform(index) { $0.rotatedPage(clockwise: true) } },
            counter: { transform(index) { $0.rotatedPage(clockwise: false) } },
            mirror: { transform(index) { $0.mirroredPage() } },
            remove: { remove(at: index) }
        )
    }

    private func swap(_ a: Int, _ b: Int) {
        guard pages.indices.contains(a), pages.indices.contains(b) else { return }
        pages.swapAt(a, b)
    }

    private func transform(_ index: Int, _ body: (UIImage) -> UIImage) {
        guard pages.indices.contains(index) else { return }
        pages[index].image = body(pages[index].image)
    }

    private func remove(at index: Int) {
        guard pages.indices.contains(index) else { return }
        pages.remove(at: index)
    }

    private func importPicked(_ items: [PhotosPickerItem]) async {
        let token = UUID()
        jobToken = token
        busy = true
        var failed = 0
        for item in items {
            if jobToken != token { return }        // 已经离开这个页面
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                failed += 1
                continue
            }
            pages.append(PdfPageItem(image: image))
        }
        busy = false
        picked = []
        result = nil
        errorText = failed > 0 ? "有 \(failed) 张照片读不出来，已跳过" : nil
        if fileName.isEmpty {
            let f = DateFormatter()
            f.dateFormat = "yyyyMMdd-HHmm"
            fileName = "扫描件-" + f.string(from: Date())
        }
    }

    // MARK: 页面设置

    private var settingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("页面设置")

            Card {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("纸张", selection: $pageSize) {
                        ForEach(PageSize.allCases) { size in
                            Text(size.label).tag(size)
                        }
                    }
                    .pickerStyle(.segmented)

                    sliderRow(title: "边距", value: String(format: "%.0f pt", margin), isFirst: true) {
                        Slider(value: $margin, in: 0...72, step: 4)
                    }

                    sliderRow(title: "质量", value: quality < 0.5 ? "省空间" : (quality > 0.85 ? "高清" : "均衡"),
                              isFirst: false) {
                        Slider(value: $quality, in: 0.3...1, step: 0.05)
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
                }
            }
        }
    }

    private func sliderRow<Content: View>(title: String,
                                          value: String,
                                          isFirst: Bool,
                                          @ViewBuilder control: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 12)).foregroundStyle(.secondary)
                Spacer()
                Text(value).font(.system(size: 11, design: .monospaced)).foregroundStyle(.tertiary)
            }
            control()
        }
    }

    // MARK: 生成

    private var actionSection: some View {
        VStack(spacing: 8) {
            if busy {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("正在处理图片…").font(.system(size: 12)).foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(height: 46)
            } else {
                GradientButton("生成 PDF（\(pages.count) 页）") {
                    generate()
                }
            }

            if let tip {
                Text(tip)
                    .font(.system(size: 12))
                    .foregroundStyle(T.strong)
            }
        }
    }

    private func generate() {
        guard !busy else { return }
        errorText = nil
        tip = nil
        let name = PdfMaker.sanitize(fileName)
        fileName = name
        busy = true
        let token = UUID()
        jobToken = token
        let images = pages.map { $0.image }
        let options = PdfOptions(pageSize: pageSize, margin: margin, quality: quality)
        DispatchQueue.global(qos: .userInitiated).async {
            var outcome: Result<URL, Error>
            do {
                outcome = .success(try PdfMaker.make(images: images, options: options, fileName: name))
            } catch {
                outcome = .failure(error)
            }
            DispatchQueue.main.async {
                guard jobToken == token else { return }
                busy = false
                switch outcome {
                case .success(let url):
                    result = PdfResult(url: url, pages: images.count)
                case .failure(let error):
                    errorText = error.localizedDescription
                }
            }
        }
    }

    // MARK: 结果

    private func resultSection(_ result: PdfResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("预览", trailing: "\(result.pages) 页 · \(result.sizeKB) KB")

            Card(padding: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    PDFPreview(url: result.url)
                        .frame(height: 380)
                        .background(Color(uiColor: .tertiarySystemFill),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    HStack(spacing: 8) {
                        Text(result.url.lastPathComponent)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 4)
                        MiniAction(title: "应用新名") { applyName() }
                    }

                    HStack(spacing: 8) {
                        ShareLink(item: result.url) {
                            Text("分享")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(T.accent, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }

                        Button {
                            exportURL = result.url
                        } label: {
                            Text("存到「文件」")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(T.accent)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(T.accent.opacity(0.1),
                                            in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("改了名称后点「应用新名」重命名文件；再改参数需要重新生成。")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 2)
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
            errorText = nil
        } catch {
            errorText = "重命名失败：\(error.localizedDescription)"
        }
    }
}

struct ExportTarget: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct ThumbActions {
    var up: (() -> Void)?
    var down: (() -> Void)?
    var clockwise: () -> Void
    var counter: () -> Void
    var mirror: () -> Void
    var remove: () -> Void
}

struct ThumbTile: View {
    let index: Int
    let page: PdfPageItem
    let canMoveUp: Bool
    let canMoveDown: Bool
    let actions: ThumbActions

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(uiColor: .tertiarySystemFill)
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay {
                    Image(uiImage: page.image)
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text("\(index + 1)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(.black.opacity(0.45), in: Capsule())
                .padding(6)
        }
        .overlay(alignment: .bottomTrailing) {
            Menu {
                if let up = actions.up {
                    Button { up() } label: { Label("上移", systemImage: "arrow.up") }
                }
                if let down = actions.down {
                    Button { down() } label: { Label("下移", systemImage: "arrow.down") }
                }
                Button { actions.clockwise() } label: { Label("顺时针旋转", systemImage: "rotate.right") }
                Button { actions.counter() } label: { Label("逆时针旋转", systemImage: "rotate.left") }
                Button { actions.mirror() } label: { Label("水平翻转", systemImage: "arrow.left.and.right") }
                Divider()
                Button(role: .destructive) { actions.remove() } label: {
                    Label("删除这页", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 22)
                    .background(.black.opacity(0.45), in: Capsule())
                    .padding(6)
            }
        }
    }
}
