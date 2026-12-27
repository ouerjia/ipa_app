import SwiftUI

struct ScanCropView: View {
    let source: UIImage
    let onCancel: () -> Void
    let onApply: ([CGPoint], ScanFilter) -> Void

    @State private var points: [CGPoint]
    @State private var filter: ScanFilter

    init(source: UIImage,
         corners: [CGPoint],
         filter: ScanFilter,
         onCancel: @escaping () -> Void,
         onApply: @escaping ([CGPoint], ScanFilter) -> Void) {
        self.source = source
        self.onCancel = onCancel
        self.onApply = onApply
        _points = State(initialValue: corners.count == 4 ? corners : ScanEngine.defaultCorners())
        _filter = State(initialValue: filter)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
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
                .background(Color.black)

                filterBar
            }
            .background(Color.black)
            .navigationTitle("校正边框")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { onCancel() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("应用") { onApply(points, filter) }
                        .fontWeight(.semibold)
                }
            }
            .toolbarBackground(.visible, for: .navigationBar)
        }
    }

    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("滤镜")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.55))
                .padding(.horizontal, M.screen)

            HStack(spacing: 8) {
                ForEach(ScanFilter.allCases) { item in
                    Button {
                        filter = item
                    } label: {
                        Text(item.label)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(filter == item ? Color.black : Color.white.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                            .background(filter == item ? Color.white : Color.white.opacity(0.12),
                                        in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, M.screen)

            Text("拖动四个角对准纸张边缘，应用后会按这个框拉正。")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.45))
                .padding(.horizontal, M.screen)
                .padding(.bottom, 10)
        }
        .padding(.top, 12)
        .background(Color.black)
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
