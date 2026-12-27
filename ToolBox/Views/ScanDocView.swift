import PhotosUI
import SwiftUI

struct ScanPage: Identifiable {
    let id = UUID()
    var source: UIImage
    var corners: [CGPoint]
    var filter: ScanFilter
    var adjust: ScanAdjust = .neutral
    var quarterTurns: Int = 0
    var flipped: Bool = false
    var result: UIImage

    var look: ScanPageLook {
        ScanPageLook(corners: corners,
                     filter: filter,
                     adjust: adjust,
                     quarterTurns: quarterTurns,
                     flipped: flipped)
    }

    /// 缩略图角标：滤镜名 + 旋转 / 翻转标记
    var badge: String {
        var text = filter.label
        if ((quarterTurns % 4) + 4) % 4 != 0 { text += " ↻" }
        if flipped { text += " ⇄" }
        return text
    }
}

struct ScanEditTarget: Identifiable {
    let id = UUID()
    let pageID: UUID
    let source: UIImage
    let look: ScanPageLook
    let label: String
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

    /// 新页的默认微调：压掉阴影、纸面提白、轻微锐化，接近全能扫描王的观感
    private static let defaultAdjust = ScanAdjust(brightness: 0,
                                                  contrast: 8,
                                                  shadow: 30,
                                                  whiten: 35,
                                                  sharpen: 15,
                                                  saturation: 0)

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
            ScanEditView(source: target.source,
                         look: target.look,
                         pageLabel: target.label,
                         pageCount: pages.count,
                         onCancel: { editing = nil },
                         onApply: { look, all in
                             editing = nil
                             reRender(target.pageID, look: look, all: all)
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
                    Text("把证件、合同、票据放进取景框，自动找边、拉正，再挑滤镜和微调。")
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
                        Button("全部设为\(item.label)") { applyFilterToAll(item) }
                    }
                    Divider()
                    Button("全部清除微调") {
                        adjustToAll(.neutral)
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

            Text("点缩略图可校正四角、套滤镜、调微调与旋转；右下角「···」可快速旋转、排序或删除。")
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
                                             look: page.look,
                                             label: "第 \(index + 1) 页")
                }

            HStack(spacing: 4) {
                tileBadge("\(index + 1)")
                tileBadge(page.badge)
                Spacer(minLength: 0)
            }
            .padding(6)
        }
        .overlay(alignment: .bottomTrailing) {
            Menu {
                Button {
                    editing = ScanEditTarget(pageID: page.id,
                                             source: page.source,
                                             look: page.look,
                                             label: "第 \(index + 1) 页")
                } label: {
                    Label("校正 / 微调", systemImage: "crop.rotate")
                }

                Button {
                    rotate(page, delta: 1)
                } label: { Label("顺时针 90°", systemImage: "rotate.right") }

                Button {
                    rotate(page, delta: -1)
                } label: { Label("逆时针 90°", systemImage: "rotate.left") }

                Button {
                    flip(page)
                } label: { Label("左右翻转", systemImage: "arrow.left.and.right.righttriangle.left.righttriangle.right") }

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
                        var look = page.look
                        look.filter = item
                        reRender(page.id, look: look, all: false)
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
                let adjust = Self.defaultAdjust
                let processed = ScanEngine.render(source: image,
                                                  corners: corners,
                                                  filter: .enhance,
                                                  adjust: adjust,
                                                  quarterTurns: 0,
                                                  flipped: false,
                                                  maxSide: 2400) ?? image
                created.append(ScanPage(source: image,
                                        corners: corners,
                                        filter: .enhance,
                                        adjust: adjust,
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

    /// 重新渲染一页；all = true 时把滤镜 / 微调 / 旋转套到所有页（各页保留自己的四角）
    private func reRender(_ pageID: UUID, look: ScanPageLook, all: Bool) {
        guard let index = pages.firstIndex(where: { $0.id == pageID }) else { return }
        busy = true

        let snapshot = pages
        let styles = ScanPageLook(corners: look.corners,
                                  filter: look.filter,
                                  adjust: look.adjust,
                                  quarterTurns: look.quarterTurns,
                                  flipped: look.flipped)

        var plans: [(UUID, ScanPageLook)] = []
        if all {
            for page in snapshot {
                var pageLook = styles
                pageLook.corners = page.corners
                plans.append((page.id, pageLook))
            }
        } else {
            let page = snapshot[index]
            var pageLook = styles
            pageLook.corners = page.corners
            if look.corners.count == 4 { pageLook.corners = look.corners }
            plans.append((pageID, pageLook))
        }

        DispatchQueue.global(qos: .userInitiated).async {
            var rendered: [UUID: (ScanPageLook, UIImage)] = [:]
            for (id, plan) in plans {
                guard let page = snapshot.first(where: { $0.id == id }) else { continue }
                let image = ScanEngine.render(source: page.source,
                                              corners: plan.corners,
                                              filter: plan.filter,
                                              adjust: plan.adjust,
                                              quarterTurns: plan.quarterTurns,
                                              flipped: plan.flipped,
                                              maxSide: 2400) ?? page.result
                rendered[id] = (plan, image)
            }
            DispatchQueue.main.async {
                for (id, pair) in rendered {
                    guard let position = pages.firstIndex(where: { $0.id == id }) else { continue }
                    pages[position].corners = pair.0.corners
                    pages[position].filter = pair.0.filter
                    pages[position].adjust = pair.0.adjust
                    pages[position].quarterTurns = pair.0.quarterTurns
                    pages[position].flipped = pair.0.flipped
                    pages[position].result = pair.1
                }
                busy = false
                result = nil
            }
        }
    }

    private func applyFilterToAll(_ filter: ScanFilter) {
        guard let first = pages.first else { return }
        var look = first.look
        look.filter = filter
        reRender(first.id, look: look, all: true)
    }

    private func adjustToAll(_ adjust: ScanAdjust) {
        guard let first = pages.first else { return }
        var look = first.look
        look.adjust = adjust
        reRender(first.id, look: look, all: true)
    }

    private func rotate(_ page: ScanPage, delta: Int) {
        var look = page.look
        look.quarterTurns = ((look.quarterTurns + delta) % 4 + 4) % 4
        reRender(page.id, look: look, all: false)
    }

    private func flip(_ page: ScanPage) {
        var look = page.look
        look.flipped.toggle()
        reRender(page.id, look: look, all: false)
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
