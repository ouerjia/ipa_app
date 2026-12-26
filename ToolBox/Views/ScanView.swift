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
        List {
            Section {
                scanCard
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 10, trailing: 16))
                    .listRowBackground(Color.clear)
            }

            if let message = ble.message {
                Section {
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(T.weak)
                }
            }

            Section {
                if visible.isEmpty {
                    EmptyHint(scanning: ble.scanning)
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(visible) { device in
                        NavigationLink {
                            DeviceView(address: device.address,
                                       name: device.name,
                                       kind: device.kind)
                        } label: {
                            DeviceRow(device: device, favorite: profiles.isFavorite(device.address))
                        }
                    }
                }
            } header: {
                HStack {
                    Text("附近设备")
                    Spacer()
                    Text("\(visible.count) 台")
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, prompt: "搜名称或地址")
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

    private var scanCard: some View {
        Card {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(T.accent.opacity(0.12))
                        .frame(width: 52, height: 52)
                    Image(systemName: ble.scanning ? "dot.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(T.accent)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(ble.scanning ? "正在扫描…" : "扫描已停止")
                        .font(.system(size: 15, weight: .semibold))
                    Text(ble.poweredOn ? "保持页面在前台，设备会实时刷新" : "蓝牙不可用")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    if ble.scanning { ble.stop() } else { ble.start() }
                } label: {
                    Text(ble.scanning ? "停" : "开始")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(T.accent, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct DeviceRow: View {
    let device: FoundDevice
    var favorite: Bool
    @EnvironmentObject private var settings: SettingsStore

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
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                SignalBars(rssi: device.rssi, color: signalColor)
                Text("\(device.rssi) dBm")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

struct EmptyHint: View {
    let scanning: Bool

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: scanning ? "dot.radiowaves.left.and.right" : "wave.3.right")
                .font(.system(size: 26))
                .foregroundStyle(.tertiary)
            Text(scanning ? "还没发现设备，靠近一点试试" : "点「扫描」开始搜索")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
    }
}
