import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var scanStore = ScanStore.shared
    @State private var tip: String?

    private var cacheText: String {
        if scanStore.pageCount == 0 { return "空" }
        let mb = Double(scanStore.bytes) / 1024 / 1024
        let size = mb >= 0.1 ? String(format: "%.1f MB", mb) : "\(max(1, scanStore.bytes / 1024)) KB"
        return "\(scanStore.pageCount) 页 · \(size)"
    }

    var body: some View {
        Form {
            Section {
                Picker("外观", selection: $settings.appearance) {
                    ForEach(Appearance.allCases) { item in
                        Text(item.label).tag(item)
                    }
                }
            } header: {
                Text("显示")
            }

            Section {
                Stepper("默认帧率 \(settings.defaultFps) fps", value: $settings.defaultFps, in: 5...24)
                Stepper("默认宽度 \(settings.defaultWidth) px", value: $settings.defaultWidth, in: 240...720, step: 60)
            } header: {
                Text("视频转 GIF")
            }

            Section {
                HStack {
                    Text("文档扫描页面")
                    Spacer()
                    Text(cacheText).foregroundStyle(.secondary)
                }
                Button(role: .destructive) {
                    if let issue = scanStore.clear() {
                        tip = issue
                    } else {
                        tip = "已清空扫描缓存"
                    }
                } label: {
                    Text("清除缓存")
                }
                .disabled(scanStore.pageCount == 0)

                if let tip {
                    Text(tip).font(.system(size: 12)).foregroundStyle(.secondary)
                } else if let issue = scanStore.lastIssue {
                    Text(issue).font(.system(size: 12)).foregroundStyle(T.weak)
                }
            } header: {
                Text("缓存")
            } footer: {
                Text("扫描页存在本机，下次进「文档扫描」会自动带回，可随时删页或改参数。清缓存后这些页就没了，已导出的 PDF 不受影响。")
            }

            Section {
                Button("恢复默认设置") {
                    settings.reset()
                }
            } footer: {
                Text("设置保存在这台设备本地，卸载即清除。")
            }

            Section {
                HStack {
                    Text("版本")
                    Spacer()
                    Text("2.4 (17)").foregroundStyle(.secondary)
                }
                Text("随身工具 · 文档扫描 / 图片转 PDF / 视频转 GIF / 节日日历")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } footer: {
                Text("全部功能在本机完成，不联网、不上传。")
            }
        }
        .onAppear { if let issue = scanStore.reload() { tip = issue } }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("完成") { dismiss() }
            }
        }
    }
}
