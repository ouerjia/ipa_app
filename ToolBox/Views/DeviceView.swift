import SwiftUI

struct DeviceView: View {
    let address: String
    let liveName: String?
    let kind: DeviceKind

    @EnvironmentObject private var profiles: ProfileStore
    @EnvironmentObject private var ble: BleScanner

    @State private var name: String = ""
    @State private var note: String = ""
    @State private var pickedKind: DeviceKind = .unknown
    @State private var session: GattSession?
    @State private var savedTip = false
    @State private var loaded = false

    init(address: String, name: String?, kind: DeviceKind) {
        self.address = address
        self.liveName = name
        self.kind = kind
    }

    private var isFavorite: Bool { profiles.isFavorite(address) }

    private var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return liveName?.isEmpty == false ? liveName! : "未命名设备"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                archiveCard
                serviceCard
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
        }
        .background(T.page)
        .navigationTitle(displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    profiles.toggleFavorite(address)
                } label: {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundStyle(isFavorite ? T.fair : T.accent)
                }
            }
        }
        .onAppear(perform: load)
        .onDisappear {
            session?.disconnect()
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let profile = profiles.profile(for: address) {
            name = profile.name
            note = profile.note
            pickedKind = DeviceKind.from(profile.kind)
        } else {
            name = liveName ?? ""
            pickedKind = kind
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            EmojiBadge(pickedKind.emoji, size: 56, tint: T.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(displayName)
                    .font(.system(size: 20, weight: .bold))
                    .lineLimit(1)
                Text("\(pickedKind.label) · \(shortAddress(address))")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                if let profile = profiles.profile(for: address) {
                    Text("记录于 " + profile.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
        }
        .padding(.top, 8)
    }

    private var archiveCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("设备档案")
                TextField("设备名称", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium))
                    .padding(12)
                    .background(Color(uiColor: .tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                HStack {
                    Text("类型").font(.system(size: 13)).foregroundStyle(.secondary)
                    Spacer()
                    Menu {
                        ForEach(allKinds, id: \.rawValue) { item in
                            Button {
                                pickedKind = item
                            } label: {
                                Text("\(item.emoji) \(item.label)")
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("\(pickedKind.emoji) \(pickedKind.label)")
                                .font(.system(size: 13, weight: .medium))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(T.accent.opacity(0.1), in: Capsule())
                    }
                }

                TextField("备注：用途、放置位置…", text: $note, axis: .vertical)
                    .lineLimit(2...4)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .padding(12)
                    .background(Color(uiColor: .tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                HStack(spacing: 10) {
                    GradientButton(savedTip ? "已保存" : "保存到档案") {
                        profiles.save(address: address,
                                      name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                      note: note,
                                      kind: pickedKind.rawValue)
                        withAnimation { savedTip = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            withAnimation { savedTip = false }
                        }
                    }
                    GhostButton("复制地址") {
                        UIPasteboard.general.string = address
                    }
                }

                if profiles.profile(for: address) != nil {
                    Button(role: .destructive) {
                        profiles.remove(address)
                        savedTip = false
                    } label: {
                        Text("删除这条档案").font(.system(size: 12))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(T.weak)
                }
            }
        }
    }

    private var allKinds: [DeviceKind] {
        [.unknown, .headphone, .watch, .keyboard, .mouse, .speaker, .phone,
         .printer, .health, .sensor, .power, .car, .tag]
    }

    private var serviceCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionLabel("GATT 服务", trailing: session?.connected == true ? "\(session?.services.count ?? 0) 个" : nil)
                }

                if let session {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(session.connected ? T.strong : (session.connecting ? T.fair : Color(uiColor: .quaternaryLabel)))
                            .frame(width: 7, height: 7)
                        Text(session.connected ? "已连接" : (session.connecting ? "连接中…" : "未连接"))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        GhostButton(session.connected ? "断开" : "连接") {
                            if session.connected { session.disconnect() } else { session.connect() }
                        }
                    }

                    if let message = session.message {
                        Text(message).font(.system(size: 11)).foregroundStyle(T.weak)
                    }

                    ForEach(session.services) { service in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Text(GattSession.serviceName(service.uuid))
                                    .font(.system(size: 13, weight: .semibold))
                                Text(String(service.uuid.prefix(8)))
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                            }
                            ForEach(service.chars) { char in
                                CharacteristicRow(char: char,
                                                  title: session.characteristicName(char.uuid),
                                                  session: session)
                            }
                        }
                        .padding(.top, 2)
                        if service.uuid != session.services.last?.uuid {
                            Divider()
                        }
                    }
                } else {
                    Text("先到「蓝牙扫描」页扫到这台设备，才能读取它的服务。")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                    GradientButton("读取服务", enabled: ble.poweredOn) {
                        if let newSession = ble.makeSession(for: FoundDevice(address: address,
                                                                             name: liveName,
                                                                             rssi: -60,
                                                                             kind: kind)) {
                            session = newSession
                            newSession.connect()
                        }
                    }
                }
            }
        }
    }
}

struct CharacteristicRow: View {
    let char: GattCharacteristic
    let title: String?
    @ObservedObject var session: GattSession
    @State private var input = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title ?? String(char.uuid.prefix(8)))
                        .font(.system(size: 12, weight: .medium))
                    Text(char.uuid)
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Pill(char.propertyText)
            }

            if let value = char.value {
                Text(value)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 8) {
                if char.readable {
                    Button("读取") { session.read(char.uuid) }
                        .font(.system(size: 11))
                }
                if char.notifying {
                    Button("订阅") { session.toggleNotify(char.uuid) }
                        .font(.system(size: 11))
                }
                if char.writable {
                    TextField("写入文本", text: $input)
                        .font(.system(size: 11))
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                    Button("发送") {
                        session.write(char.uuid, text: input)
                    }
                    .font(.system(size: 11, weight: .semibold))
                }
                Spacer()
            }
            .buttonStyle(.plain)
            .foregroundStyle(T.accent)
        }
        .padding(10)
        .background(Color(uiColor: .tertiarySystemFill).opacity(0.5),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
