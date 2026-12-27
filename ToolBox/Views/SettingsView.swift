import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var profiles: ProfileStore
    @Environment(\.dismiss) private var dismiss
    @State private var confirmClear = false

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
                Toggle("按信号强度排序", isOn: $settings.sortBySignal)
                Toggle("星标设备置顶", isOn: $settings.pinFavorites)
                Toggle("隐藏未命名设备", isOn: $settings.hideUnnamed)
                Toggle("显示估算距离", isOn: $settings.showDistance)
            } header: {
                Text("扫描")
            } footer: {
                Text("距离由信号强度估算，遮挡和人体会明显影响结果。")
            }

            Section {
                Stepper("默认帧率 \(settings.defaultFps) fps", value: $settings.defaultFps, in: 5...24)
                Stepper("默认宽度 \(settings.defaultWidth) px", value: $settings.defaultWidth, in: 240...720, step: 60)
            } header: {
                Text("视频转 GIF")
            }

            Section {
                HStack {
                    Text("已记录设备")
                    Spacer()
                    Text("\(profiles.items.count) 台").foregroundStyle(.secondary)
                }
                Button(role: .destructive) {
                    confirmClear = true
                } label: {
                    Text("清空全部档案")
                }
            } header: {
                Text("数据")
            } footer: {
                Text("档案与设置都保存在这台设备本地，卸载即清除。")
            }

            Section {
                Button("恢复默认设置") {
                    settings.reset()
                }
            }

            Section {
                HStack {
                    Text("版本")
                    Spacer()
                    Text("1.5 (7)").foregroundStyle(.secondary)
                }
                Text("随身工具 · 蓝牙扫描 / 设备档案 / 视频转 GIF / 图片转 PDF / 证件扫描 / Python 速查 / 节日日历")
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
        .alert("清空全部档案？", isPresented: $confirmClear) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) { profiles.clear() }
        } message: {
            Text("清空后无法恢复。")
        }
    }
}
