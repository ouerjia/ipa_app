import SwiftUI

struct ScanView: View {
    @EnvironmentObject private var ble: BleScanner
    @EnvironmentObject private var profiles: ProfileStore
    @EnvironmentObject private var settings: SettingsStore
    @State private var query = ""

    private var visible: [FoundDevice] {
        var list = ble.devices
        if settings.hideUnnamed {
            list = list.filter { $0.name?.isEmpty == false }
        }
        if !query.trimmingCharacters(in: .whitespaces).isEmpty {
            let q = query.lowercased()
            list = list.filter {
                $0.displayName.lowercased().contains(q) || $0.address.lowercased().contains(q)
            }
        }
        if settings.sortBySignal {
            list.sort { a, b in
                if settings.pinFavorites {
                    let fa = profiles.isFavorite(a.address)
                    let fb = profiles.isFavorite(b.address)
                    if fa != fb { return fa }
                }
                return a.rssi > b.rssi
            }
        } else {
            list.sort { $0.displayName < $1.displayName }
        }
        return list
    }

    var body: some View {
        VStack(spacing: 0) {
            statusBar
                .padding(.horizontal, M.screen)
                .padding(.top, 8)
                .padding(.bottom, 12)

            List {
                if let message = ble.message {
                    Section {
                        Text(message)
                            .font(.system(size: 12))
                            .foregroundStyle(T.weak)
                    }
                }

                Section {
                    if visible.isEmpty {
                        EmptyHint(scanning: ble.scanning)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    } else {
                        ForEach(visible) { device in
                            NavigationLink {
                                DeviceView(address: device.address,
                                           name: device.name,
                                           kind: device.kind)
                            } label: {
                                DeviceRow(device: device,
                                          favorite: profiles.isFavorite(device.address))
                            }
                            .listRowInsets(EdgeInsets(top: 6, leading: M.screen,
                                                      bottom: 6, trailing: M.screen))
                        }
                    }
                } header: {
                    SectionLabel("附近设备", trailing: "\(visible.count) 台")
                        .listRowInsets(EdgeInsets(top: 0, leading: M.screen,
                                                  bottom: 4, trailing: M.screen))
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(T.page)
            .searchable(text: $query, prompt: "搜名称或地址")
        }
        .background(T.page)
        .navigationTitle("蓝牙扫描")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(ble.scanning ? "停止" : "扫描") {
                    if ble.scanning { ble.stop() } else { ble.start() }
                }
                .fontWeight(.semibold)
            }
        }
        .onAppear {
            if ble.poweredOn && ble.devices.isEmpty { ble.start() }
        }
        .onDisappear { ble.stop() }
    }

    // 状态条：固定在列表上方，不随滚动、也不套两层卡片
    private var statusBar: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(T.accent.opacity(0.12))
                    .frame(width: 44, height: 44)
                Image(systemName: ble.scanning ? "dot.radiowaves.left.and.right"
                                               : "antenna.radiowaves.left.and.right")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(T.accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(ble.scanning ? "正在扫描" : "扫描已停止")
                    .font(.system(size: 15, weight: .semibold))
                Text(ble.poweredOn ? "保持本页在前台，列表会实时刷新" : "蓝牙不可用")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button {
                if ble.scanning { ble.stop() } else { ble.start() }
            } label: {
                Text(ble.scanning ? "停止" : "开始扫描")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(T.accent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(T.card, in: RoundedRectangle(cornerRadius: M.cardRadius, style: .continuous))
    }
}

struct DeviceRow: View {
    let device: FoundDevice
    var favorite: Bool

    private var signalColor: Color {
        if device.rssi >= -60 { return T.strong }
        if device.rssi >= -75 { return T.fair }
        return T.weak
    }

    var body: some View {
        HStack(spacing: 12) {
            EmojiBadge(device.kind.emoji, size: 38, tint: signalColor)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(device.displayName)
                        .font(.system(size: 15, weight: .medium))
                        .lineLimit(1)
                    if favorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(T.fair)
                    }
                }
                Text("\(device.kind.label) · \(device.distanceText)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                SignalBars(rssi: device.rssi, color: signalColor)
                Text("\(device.rssi)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 34, alignment: .trailing)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 14)
        .background(T.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct EmptyHint: View {
    let scanning: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: scanning ? "dot.radiowaves.left.and.right" : "wave.3.right")
                .font(.system(size: 26))
                .foregroundStyle(.tertiary)
            Text(scanning ? "还没发现设备，靠近一点试试" : "点「开始扫描」搜索周边")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
