import PhotosUI
import SwiftUI

struct ScanPage: Identifiable {
    let id = UUID()
    var source: UIImage
    var corners: [CGPoint]
    var filter: ScanFilter
    var result: UIImage
}

struct ScanEditTarget: Identifiable {
    let id = UUID()
    let pageID: UUID
    let source: UIImage
    let corners: [CGPoint]
    let filter: ScanFilter
}

struct ScanDocView: View {
    @State private var pages: [ScanPage] = []
    @State private var picked: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var editing: ScanEditTarget?
    @State private var fileName = ""
    @State private var quality: Double = 0.75
    @State private var busy = false
    @State private var errorText: String?
    @State private var tip: String?
    @State private var result: PdfResult?
    @State private var exportURL: URL?

    private let columns = [GridItem(.flexible(), spacing: 10),
                           GridItem(.flexible(), spacing: 10)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: M.gap) {
                captureSection
                if !pages.isEmpty {
                    pagesSection
                    exportSection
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
        .navigationTitle("证件扫描")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                showCamera = false
                addImages([image])
            }
            .ignoresSafeArea()
        }
        .sheet(item: $editing) { target in
            ScanCropView(source: target.source,
                         corners: target.corners,
                         filter: target.filter,
                         onCancel: { editing = nil },
                         onApply: { corners, filter in
                             editing = nil
                             reRender(target.pageID, corners: corners, filter: filter)
                         })
        }
        .onChange(of: picked) { _, items in
            guard !items.isEmpty else { return }
            Task { await load(items) }
        }
        .sheet(item: Binding(
            get: { exportURL.map { ExportTarget(url: $0) } },
            set: { exportURL = $0?.url }
        )) { target in
            DocumentExporter(url: target.url)
                .ignoresSafeArea()
        }
    }

    // MARK: 采集

    private var captureSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("采集", trailing: pages.isEmpty ? nil : "\(pages.count) 页")

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text("把证件、合同、票据放进取景框，自动找边、拉正，再挑一个滤镜。")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        Button {
                            if CameraPicker.isAvailable {
                                showCamera = true
                            } else {
                                errorText = "此设备没有可用相机，请用相册导入"
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "camera")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("拍照")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(T.hero, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        PhotosPicker(selection: $picked, maxSelectionCount: 20,
                                     matching: .images, photoLibrary: .shared()) {
                            HStack(spacing: 6) {
                                Image(systemName: "photo.on.rectangle")
                                    .font(.system(size: 13, weight: .semibold))
                                Text("相册导入")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundStyle(T.accent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(T.accent.opacity(0.1),
                                        in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    if busy {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("正在识别与拉正…").font(.system(size: 11)).foregroundStyle(.secondary)
                            Spacer()
                        }
                    }
                }
            }
        }
    }

    // MARK: 页面

    private var pagesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SectionLabel("页面", trailing: "\(pages.count) 页")
                Spacer(minLength: 8)
                Menu {
                    ForEach(ScanFilter.allCases) { item in
                        Button("全部设为\(item.label)") { applyToAll(item) }
                    }
                    Divider()
                    Button("清空全部", role: .destructive) {
                        pages = []
                        result = nil
                        fileName = ""
                    }
                } label: {
                    Text("批量")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(T.accent)
                }
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                    pageTile(page, index: index)
                }
            }

            Text("点缩略图可以重调四角与滤镜；右下角「···」可排序、换滤镜或删除。")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 2)
        }
    }

    private func pageTile(_ page: ScanPage, index: Int) -> some View {
        ZStack(alignment: .topLeading) {
            Color(uiColor: .tertiarySystemFill)
                .aspectRatio(3.0 / 4.0, contentMode: .fit)
                .overlay {
                    Image(uiImage: page.result)
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .contentShape(Rectangle())
                .onTapGesture {
                    editing = ScanEditTarget(pageID: page.id,
                                             source: page.source,
                                             corners: page.corners,
                                             filter: page.filter)
                }

            HStack(spacing: 4) {
                tileBadge("\(index + 1)")
                tileBadge(page.filter.label)
                Spacer(minLength: 0)
            }
            .padding(6)
        }
        .overlay(alignment: .bottomTrailing) {
            Menu {
                Button {
                    editing = ScanEditTarget(pageID: page.id,
                                             source: page.source,
                                             corners: page.corners,
                                             filter: page.filter)
                } label: {
                    Label("调整边框 / 滤镜", systemImage: "crop.rotate")
                }

                if index > 0 {
                    Button {
                        pages.swapAt(index, index - 1)
                    } label: { Label("上移", systemImage: "arrow.up") }
                }
                if index < pages.count - 1 {
                    Button {
                        pages.swapAt(index, index + 1)
                    } label: { Label("下移", systemImage: "arrow.down") }
                }

                Divider()

                ForEach(ScanFilter.allCases) { item in
                    Button {
                        reRender(page.id, corners: page.corners, filter: item)
                    } label: {
                        Label(item.label, systemImage: page.filter == item ? "checkmark" : "circle")
                    }
                }

                Divider()

                Button(role: .destructive) {
                    pages.removeAll { $0.id == page.id }
                    result = nil
                } label: {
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

    private func tileBadge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(.black.opacity(0.45), in: Capsule())
    }

    // MARK: 导出

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("导出")

            Card {
                VStack(alignment: .leading, spacing: 14) {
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

                    if busy {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("处理中…").font(.system(size: 12)).foregroundStyle(.secondary)
                            Spacer()
                        }
                        .frame(height: 46)
                    } else {
                        GradientButton("生成 PDF（\(pages.count) 页）") { generate() }
                    }

                    if let tip {
                        Text(tip).font(.system(size: 12)).foregroundStyle(T.strong)
                    }
                }
            }
        }
    }

    private func resultSection(_ result: PdfResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("预览", trailing: "\(result.pages) 页 · \(result.sizeKB) KB")

            Card(padding: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    PDFPreview(url: result.url)
                        .frame(height: 360)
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
                                .frame(height: 40)
                                .background(T.accent.opacity(0.1),
                                            in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: 处理

    private func load(_ items: [PhotosPickerItem]) async {
        busy = true
        var images: [UIImage] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                images.append(image)
            }
        }
        picked = []
        if images.isEmpty {
            busy = false
            errorText = "这几张图读不出来，换几张试试"
            return
        }
        addImages(images)
    }

    private func addImages(_ images: [UIImage]) {
        guard !images.isEmpty else { return }
        busy = true
        errorText = nil
        DispatchQueue.global(qos: .userInitiated).async {
            var created: [ScanPage] = []
            for image in images {
                let corners = ScanEngine.detectCorners(in: image)
                let processed = ScanEngine.process(image, corners: corners, filter: .enhance) ?? image
                created.append(ScanPage(source: image,
                                        corners: corners,
                                        filter: .enhance,
                                        result: processed))
            }
            DispatchQueue.main.async {
                pages.append(contentsOf: created)
                if fileName.trimmingCharacters(in: .whitespaces).isEmpty {
                    fileName = defaultFileName()
                }
                busy = false
                result = nil
                tip = nil
            }
        }
    }

    private func reRender(_ pageID: UUID, corners: [CGPoint], filter: ScanFilter) {
        guard let index = pages.firstIndex(where: { $0.id == pageID }) else { return }
        busy = true
        let source = pages[index].source
        DispatchQueue.global(qos: .userInitiated).async {
            let processed = ScanEngine.process(source, corners: corners, filter: filter) ?? source
            DispatchQueue.main.async {
                guard let current = pages.firstIndex(where: { $0.id == pageID }) else {
                    busy = false
                    return
                }
                pages[current].corners = corners
                pages[current].filter = filter
                pages[current].result = processed
                busy = false
                result = nil
            }
        }
    }

    private func applyToAll(_ filter: ScanFilter) {
        guard !pages.isEmpty else { return }
        busy = true
        let snapshot = pages
        DispatchQueue.global(qos: .userInitiated).async {
            var updated: [UIImage] = []
            for page in snapshot {
                updated.append(ScanEngine.process(page.source,
                                                  corners: page.corners,
                                                  filter: filter) ?? page.result)
            }
            DispatchQueue.main.async {
                for (offset, image) in updated.enumerated() where offset < pages.count {
                    pages[offset].filter = filter
                    pages[offset].result = image
                }
                busy = false
                result = nil
            }
        }
    }

    private func generate() {
        errorText = nil
        tip = nil
        let name = PdfMaker.sanitize(fileName)
        fileName = name
        busy = true
        let images = pages.map { $0.result }
        let options = PdfOptions(pageSize: .a4Portrait, margin: 16, quality: quality)
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let url = try PdfMaker.make(images: images, options: options, fileName: name)
                DispatchQueue.main.async {
                    result = PdfResult(url: url, pages: images.count)
                    busy = false
                }
            } catch {
                DispatchQueue.main.async {
                    errorText = error.localizedDescription
                    busy = false
                }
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
        do {
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: current.url, to: target)
            current.url = target
            result = current
            fileName = target.deletingPathExtension().lastPathComponent
            tip = "已重命名为 \(target.lastPathComponent)"
        } catch {
            errorText = "重命名失败，重新生成一次即可"
        }
    }

    private func defaultFileName() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmm"
        return "扫描-" + f.string(from: Date())
    }
}
