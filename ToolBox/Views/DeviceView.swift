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
        if let liveName, !liveName.isEmpty { return liveName }
        return "未命名设备"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: M.gap) {
                header
                archiveCard
                serviceCard
            }
            .padding(.horizontal, M.screen)
            .padding(.top, 6)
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

    // 页头：只放身份信息，操作都收到下面卡片里
    private var header: some View {
        HStack(spacing: 14) {
            EmojiBadge(pickedKind.emoji, size: 52, tint: T.accent)
            VStack(alignment: .leading, spacing: 3) {
                Text(displayName)
                    .font(.system(size: 20, weight: .bold))
                    .lineLimit(1)
                Text("\(pickedKind.label) · \(shortAddress(address))")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                if let profile = profiles.profile(for: address) {
                    Text("上次记录 " + profile.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var archiveCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("设备档案")

                // 名称 + 类型同一行，避免纵向被拉长
                HStack(spacing: 10) {
                    TextField("给这台设备起个名字", text: $name)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15, weight: .medium))
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .background(Color(uiColor: .tertiarySystemFill),
                                    in: RoundedRectangle(cornerRadius: M.innerRadius, style: .continuous))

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
                            Text(pickedKind.emoji).font(.system(size: 13))
                            Text(pickedKind.label)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(T.accent)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(T.accent.opacity(0.7))
                        }
                        .padding(.horizontal, 11)
                        .frame(height: 42)
                        .background(T.accent.opacity(0.1),
                                    in: RoundedRectangle(cornerRadius: M.innerRadius, style: .continuous))
                    }
                }

                TextField("备注：用途、放在哪…", text: $note, axis: .vertical)
                    .lineLimit(2...4)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .padding(12)
                    .background(Color(uiColor: .tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: M.innerRadius, style: .continuous))

                // 主次操作等高一行，右侧只留图标按钮
                HStack(spacing: 10) {
                    Button {
                        profiles.save(address: address,
                                      name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                      note: note,
                                      kind: pickedKind.rawValue)
                        withAnimation { savedTip = true }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            withAnimation { savedTip = false }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: savedTip ? "checkmark" : "square.and.arrow.down")
                                .font(.system(size: 12, weight: .semibold))
                            Text(savedTip ? "已保存" : "保存到档案")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(T.hero, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        UIPasteboard.general.string = address
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(T.accent)
                            .frame(width: 46, height: 46)
                            .background(T.accent.opacity(0.1),
                                        in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Text(address)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                if profiles.profile(for: address) != nil {
                    Divider()
                    Button(role: .destructive) {
                        profiles.remove(address)
                        savedTip = false
                    } label: {
                        Text("删除这条档案")
                            .font(.system(size: 12))
                            .foregroundStyle(T.weak)
                    }
                    .buttonStyle(.plain)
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
                HStack(spacing: 8) {
                    SectionLabel("GATT 服务",
                                 trailing: session?.connected == true ? "\(session?.services.count ?? 0) 个" : nil)
                    if let session {
                        Button {
                            if session.connected { session.disconnect() } else { session.connect() }
                        } label: {
                            Text(session.connected ? "断开" : (session.connecting ? "连接中" : "连接"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(session.connected ? T.weak : T.accent)
                                .padding(.horizontal, 12)
                                .frame(height: 26)
                                .background((session.connected ? T.weak : T.accent).opacity(0.1),
                                            in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(session.connecting)
                    }
                }

                if let session {
                    if let message = session.message {
                        Text(message).font(.system(size: 11)).foregroundStyle(T.weak)
                    }

                    if session.services.isEmpty {
                        Text(session.connected ? "正在读取服务…" : "连接后可读取服务与特征值")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 6)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(session.services) { service in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 6) {
                                        Text(GattSession.serviceName(service.uuid))
                                            .font(.system(size: 12, weight: .semibold))
                                        Text(String(service.uuid.prefix(8)))
                                            .font(.system(size: 9, design: .monospaced))
                                            .foregroundStyle(.tertiary)
                                        Spacer(minLength: 0)
                                        Text("\(service.chars.count) 项")
                                            .font(.system(size: 9))
                                            .foregroundStyle(.tertiary)
                                    }
                                    ForEach(service.chars) { char in
                                        CharacteristicRow(char: char,
                                                          title: session.characteristicName(char.uuid),
                                                          session: session)
                                    }
                                }
                                .padding(10)
                                .background(Color(uiColor: .tertiarySystemFill).opacity(0.55),
                                            in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                            }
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
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title ?? String(char.uuid.prefix(8)))
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 6)
                Pill(char.propertyText)
            }

            Text(char.uuid)
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)

            if let value = char.value {
                Text(value)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if char.readable || char.notifying || char.writable {
                HStack(spacing: 6) {
                    if char.readable {
                        MiniAction(title: "读取") { session.read(char.uuid) }
                    }
                    if char.notifying {
                        MiniAction(title: "订阅") { session.toggleNotify(char.uuid) }
                    }
                    if char.writable {
                        TextField("写入文本", text: $input)
                            .font(.system(size: 11))
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 9)
                            .frame(height: 26)
                            .background(Color(uiColor: .secondarySystemGroupedBackground),
                                        in: Capsule())
                        MiniAction(title: "发送", filled: true) {
                            session.write(char.uuid, text: input)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct MiniAction: View {
    let title: String
    var filled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(filled ? Color.white : T.accent)
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(filled ? T.accent : T.accent.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
