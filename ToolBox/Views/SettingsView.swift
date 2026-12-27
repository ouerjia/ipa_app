import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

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
                    Text("1.8 (10)").foregroundStyle(.secondary)
                }
                Text("随身工具 · 证件扫描 / 图片转 PDF / 视频转 GIF / Python 速查 / 节日日历")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            } footer: {
                Text("全部功能在本机完成，不联网、不上传。")
            }
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("完成") { dismiss() }
            }
        }
    }
}
