import Photos
import SwiftUI

struct GifView: View {
    @EnvironmentObject private var settings: SettingsStore

    @State private var showPicker = false
    @State private var videoURL: URL?
    @State private var info: VideoInfo?
    @State private var start: Double = 0
    @State private var length: Double = 2
    @State private var fps: Double = 12
    @State private var width: Double = 480
    @State private var busy = false
    @State private var progress: Double = 0
    @State private var output: GifMaker.Output?
    @State private var errorText: String?
    @State private var savedTip: String?
    @State private var jobToken = UUID()

    private var end: Double { min((info?.duration ?? 0), start + max(0.3, length)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                sourceCard
                if info != nil {
                    rangeCard
                    optionCard
                    actionCard
                }
                if let output {
                    resultCard(output)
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
        .navigationTitle("视频转 GIF")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPicker) {
            VideoPicker { url in
                Task { await load(url) }
            }
            .ignoresSafeArea()
        }
        .onAppear {
            fps = Double(settings.defaultFps)
            width = Double(settings.defaultWidth)
        }
        .onDisappear {
            jobToken = UUID()
            busy = false
        }
    }

    private func load(_ url: URL) async {
        errorText = nil
        output = nil
        let token = UUID()
        jobToken = token
        busy = true
        let probed = await GifMaker.probe(url)
        guard jobToken == token else { return }
        busy = false
        guard let probed else {
            errorText = "读不到这个视频，换一个试试"
            return
        }
        videoURL = url
        info = probed
        start = 0
        length = min(2, max(0.5, probed.duration / 2))
    }

    private var sourceCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("源视频")
                if let info {
                    HStack(spacing: 12) {
                        EmojiBadge("🎬", size: 44, tint: T.orange)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("已选择")
                                .font(.system(size: 15, weight: .semibold))
                            Text("\(Int(info.width)) × \(Int(info.height)) · \(String(format: "%.1f", info.duration)) 秒")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        GhostButton("换一个") { showPicker = true }
                    }
                } else {
                    Button {
                        showPicker = true
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.down")
                                .font(.system(size: 24))
                                .foregroundStyle(T.orange)
                            Text("从相册选择视频")
                                .font(.system(size: 14, weight: .medium))
                            Text("只在本地转换，不会上传")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 26)
                        .background(Color(uiColor: .tertiarySystemFill),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var rangeCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionLabel("截取范围", trailing: String(format: "%.1f – %.1f 秒", start, end))
                VStack(spacing: 10) {
                    HStack {
                        Text("起点").font(.system(size: 12)).foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .leading)
                        Slider(value: $start, in: 0...max(0.1, (info?.duration ?? 1) - 0.3), step: 0.1)
                    }
                    HStack {
                        Text("时长").font(.system(size: 12)).foregroundStyle(.secondary)
                            .frame(width: 34, alignment: .leading)
                        Slider(value: $length, in: 0.3...max(0.4, min(8, info?.duration ?? 3)), step: 0.1)
                        Text(String(format: "%.1fs", length))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 48, alignment: .trailing)
                    }
                }
            }
        }
    }

    private var optionCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                SectionLabel("输出参数")
                HStack {
                    Text("帧率").font(.system(size: 12)).foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .leading)
                    Slider(value: $fps, in: 5...24, step: 1)
                    Text("\(Int(fps)) fps")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 52, alignment: .trailing)
                }
                HStack {
                    Text("宽度").font(.system(size: 12)).foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .leading)
                    Slider(value: $width, in: 240...720, step: 60)
                    Text("\(Int(width)) px")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 52, alignment: .trailing)
                }
                Text("预计 \(Int(length * fps)) 帧，宽度越小体积越小")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private var actionCard: some View {
        VStack(spacing: 10) {
            if busy {
                VStack(alignment: .leading, spacing: 8) {
                    ProgressView(value: progress)
                        .tint(T.orange)
                    Text("正在转换 \(Int(progress * 100))%")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            } else {
                GradientButton("生成 GIF", enabled: videoURL != nil) {
                    Task { await render() }
                }
            }
            if let savedTip {
                Text(savedTip)
                    .font(.system(size: 12))
                    .foregroundStyle(T.strong)
            }
        }
    }

    private func resultCard(_ output: GifMaker.Output) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("结果", trailing: "\(output.sizeKB) KB")
                AnimatedGifView(url: output.url)
                    .frame(maxWidth: .infinity)
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                Text("\(output.frames) 帧 · \(output.width) × \(output.height)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    ShareLink(item: output.url) {
                        Text("分享")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 9)
                            .background(T.accent, in: Capsule())
                    }
                    GhostButton("存到相册") { saveToLibrary(output.url) }
                    Spacer()
                }
            }
        }
    }

    private func render() async {
        guard let videoURL, !busy else { return }
        errorText = nil
        output = nil
        savedTip = nil
        let token = UUID()
        jobToken = token
        busy = true
        progress = 0
        do {
            let result = try await GifMaker.make(videoURL: videoURL,
                                                 start: start,
                                                 end: end,
                                                 fps: Int(fps),
                                                 targetWidth: width) { value in
                DispatchQueue.main.async {
                    if jobToken == token { progress = value }
                }
            }
            guard jobToken == token else { return }
            output = result
        } catch {
            guard jobToken == token else { return }
            errorText = error.localizedDescription
        }
        if jobToken == token { busy = false }
    }

    private func saveToLibrary(_ url: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { savedTip = "没有相册写入权限" }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
            } completionHandler: { ok, _ in
                DispatchQueue.main.async {
                    savedTip = ok ? "已保存到相册" : "保存失败"
                }
            }
        }
    }
}
