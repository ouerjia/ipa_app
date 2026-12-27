import SwiftUI

/// 一页的全部外观参数：裁剪框 + 滤镜 + 微调 + 旋转翻转
struct ScanPageLook: Equatable {
    var corners: [CGPoint]
    var filter: ScanFilter
    var adjust: ScanAdjust
    var quarterTurns: Int
    var flipped: Bool
}

struct ScanEditView: View {
    let source: UIImage
    let pageLabel: String
    let pageCount: Int
    let onCancel: () -> Void
    let onApply: (ScanPageLook, Bool) -> Void

    @State private var points: [CGPoint]
    @State private var filter: ScanFilter
    @State private var adjust: ScanAdjust
    @State private var turns: Int
    @State private var flipped: Bool

    @State private var mode: Mode = .crop
    @State private var preview: UIImage?
    @State private var previewing = false
    @State private var renderTask: Task<Void, Never>?
    @State private var applyAll = false

    private enum Mode: String, CaseIterable, Identifiable {
        case crop = "校正边框"
        case adjust = "微调"

        var id: String { rawValue }
    }

    init(source: UIImage,
         look: ScanPageLook,
         pageLabel: String,
         pageCount: Int,
         onCancel: @escaping () -> Void,
         onApply: @escaping (ScanPageLook, Bool) -> Void) {
        self.source = source
        self.pageLabel = pageLabel
        self.pageCount = pageCount
        self.onCancel = onCancel
        self.onApply = onApply
        _points = State(initialValue: look.corners.count == 4 ? look.corners : ScanEngine.defaultCorners())
        _filter = State(initialValue: look.filter)
        _adjust = State(initialValue: look.adjust)
        _turns = State(initialValue: look.quarterTurns)
        _flipped = State(initialValue: look.flipped)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                modeBar
                stage
                controls
                bottomBar
            }
            .background(T.page)
            .navigationTitle(pageLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { onCancel() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("重置") {
                        adjust = .neutral
                        turns = 0
                        flipped = false
                    }
                    .foregroundStyle(T.accent)
                }
            }
            .onAppear { refreshPreview() }
            .onDisappear { renderTask?.cancel() }
            .onChange(of: filter) { _, _ in refreshPreview() }
            .onChange(of: adjust) { _, _ in refreshPreview() }
            .onChange(of: turns) { _, _ in refreshPreview() }
            .onChange(of: flipped) { _, _ in refreshPreview() }
            .onChange(of: points) { _, _ in refreshPreview() }
            .onChange(of: mode) { _, _ in refreshPreview() }
        }
    }

    // MARK: 顶部切换

    private var modeBar: some View {
        HStack(spacing: 6) {
            ForEach(Mode.allCases) { item in
                Button {
                    mode = item
                } label: {
                    Text(item.rawValue)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(mode == item ? Color.white : .secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(mode == item ? T.accent : Color.clear,
                                    in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
        .padding(.horizontal, M.screen)
        .padding(.vertical, 8)
    }

    // MARK: 画面

    private var stage: some View {
        ZStack {
            Color.black
            if mode == .crop {
                cropCanvas
            } else {
                adjustPreview
            }
        }
        .frame(height: 300)
        .clipped()
    }

    private var cropCanvas: some View {
        GeometryReader { geo in
            let rect = fittedRect(in: geo.size)
            ZStack(alignment: .topLeading) {
                Color.black

                Image(uiImage: source)
                    .resizable()
                    .scaledToFit()

                dimMask(size: geo.size, rect: rect)
                quadOutline(rect: rect)

                ForEach(0..<4, id: \.self) { index in
                    handle(at: absolute(points[index], in: rect))
                        .gesture(
                            DragGesture(minimumDistance: 0, coordinateSpace: .named("crop"))
                                .onChanged { value in
                                    let x = (value.location.x - rect.minX) / max(rect.width, 1)
                                    let y = (value.location.y - rect.minY) / max(rect.height, 1)
                                    points[index] = CGPoint(x: min(1, max(0, x)),
                                                            y: min(1, max(0, y)))
                                }
                        )
                }
            }
            .coordinateSpace(name: "crop")
        }
    }

    private var adjustPreview: some View {
        ZStack {
            if let preview {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFit()
                    .padding(10)
            } else {
                Text("正在渲染…")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.6))
            }

            if previewing {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(0.9)
                    .padding(8)
                    .background(.black.opacity(0.35), in: Circle())
            }
        }
    }

    // MARK: 控制区

    private var controls: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                filterBar
                if mode == .adjust {
                    adjustPanel
                }
                transformRow
                if pageCount > 1 {
                    Toggle("同时应用到全部 \(pageCount) 页", isOn: $applyAll)
                        .font(.system(size: 12))
                        .tint(T.accent)
                }
            }
            .padding(.horizontal, M.screen)
            .padding(.vertical, 14)
        }
    }

    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("滤镜")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ForEach(ScanFilter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        Text(item.label)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(filter == item ? Color.white : .secondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .background(filter == item ? T.accent : Color(uiColor: .tertiarySystemFill),
                                        in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var adjustPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("微调")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            sliderRow("亮度", value: $adjust.brightness, range: -50...50)
            sliderRow("对比度", value: $adjust.contrast, range: -50...50)
            sliderRow("去阴影", value: $adjust.shadow, range: 0...100)
            sliderRow("纸白", value: $adjust.whiten, range: 0...100)
            sliderRow("锐化", value: $adjust.sharpen, range: 0...100)
            sliderRow("饱和度", value: $adjust.saturation, range: -100...100)

            Text("去阴影与纸白需要更久的处理时间，出结果前预览会稍微等一下。")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
    }

    private func sliderRow(_ title: String,
                           value: Binding<Double>,
                           range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                    .font(.system(size: 12))
                Spacer()
                Text("\(Int(value.wrappedValue))")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                if value.wrappedValue != 0 {
                    Button {
                        value.wrappedValue = 0
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(T.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
            Slider(value: value, in: range, step: 1)
                .tint(T.accent)
        }
    }

    private var transformRow: some View {
        HStack(spacing: 8) {
            transformButton("rotate.left", "左转") { turns -= 1 }
            transformButton("rotate.right", "右转") { turns += 1 }
            transformButton("arrow.left.and.right.righttriangle.left.righttriangle.right",
                            flipped ? "已翻转" : "左右翻",
                            active: flipped) { flipped.toggle() }
        }
    }

    private func transformButton(_ icon: String, _ title: String,
                                 active: Bool = false,
                                 action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(active ? Color.white : T.accent)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(active ? T.accent : T.accent.opacity(0.1),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var bottomBar: some View {
        VStack(spacing: 8) {
            GradientButton(applyAll ? "应用到全部" : "应用到本页") {
                onApply(currentLook, applyAll)
            }
            Text(mode == .crop
                 ? "拖动四角对准纸张边缘，应用后按这个框拉正。"
                 : "微调只改渲染结果，原图不动；随时可以重置。")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, M.screen)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .background(T.page)
    }

    private var currentLook: ScanPageLook {
        ScanPageLook(corners: points,
                     filter: filter,
                     adjust: adjust,
                     quarterTurns: turns,
                     flipped: flipped)
    }

    // MARK: 预览渲染（合并短时间内的多次改动）

    private func refreshPreview() {
        renderTask?.cancel()
        previewing = true

        let corners = points
        let currentFilter = filter
        let currentAdjust = adjust
        let currentTurns = turns
        let currentFlip = flipped
        let image = source

        renderTask = Task {
            try? await Task.sleep(nanoseconds: 180_000_000)
            if Task.isCancelled { return }

            let rendered = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                ScanEngine.render(source: image,
                                  corners: corners,
                                  filter: currentFilter,
                                  adjust: currentAdjust,
                                  quarterTurns: currentTurns,
                                  flipped: currentFlip,
                                  maxSide: 820)
            }.value

            if Task.isCancelled { return }
            preview = rendered
            previewing = false
        }
    }

    // MARK: 几何

    private func fittedRect(in size: CGSize) -> CGRect {
        guard source.size.width > 0, source.size.height > 0 else {
            return CGRect(origin: .zero, size: size)
        }
        let scale = min(size.width / source.size.width, size.height / source.size.height)
        let width = source.size.width * scale
        let height = source.size.height * scale
        return CGRect(x: (size.width - width) / 2,
                      y: (size.height - height) / 2,
                      width: width,
                      height: height)
    }

    private func absolute(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + point.x * rect.width,
                y: rect.minY + point.y * rect.height)
    }

    private func quadPath(_ rect: CGRect) -> Path {
        var path = Path()
        let quad = points.map { absolute($0, in: rect) }
        guard quad.count == 4 else { return path }
        path.move(to: quad[0])
        path.addLine(to: quad[1])
        path.addLine(to: quad[2])
        path.addLine(to: quad[3])
        path.closeSubpath()
        return path
    }

    private func dimMask(size: CGSize, rect: CGRect) -> some View {
        Path { path in
            path.addRect(CGRect(origin: .zero, size: size))
            let quad = points.map { absolute($0, in: rect) }
            guard quad.count == 4 else { return }
            path.move(to: quad[0])
            path.addLine(to: quad[1])
            path.addLine(to: quad[2])
            path.addLine(to: quad[3])
            path.closeSubpath()
        }
        .fill(Color.black.opacity(0.5), style: FillStyle(eoFill: true))
        .allowsHitTesting(false)
    }

    private func quadOutline(rect: CGRect) -> some View {
        quadPath(rect)
            .stroke(Color.white, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
            .allowsHitTesting(false)
    }

    private func handle(at point: CGPoint) -> some View {
        ZStack {
            Circle()
                .fill(T.accent.opacity(0.28))
                .frame(width: 40, height: 40)
            Circle()
                .fill(Color.white)
                .frame(width: 20, height: 20)
                .overlay(Circle().stroke(T.accent, lineWidth: 3))
                .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
        }
        .frame(width: 44, height: 44)
        .contentShape(Circle())
        .position(point)
    }
}
