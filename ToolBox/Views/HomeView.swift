import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var profiles: ProfileStore
    @EnvironmentObject private var settings: SettingsStore
    @State private var showSettings = false

    private var nextFestival: Festival? {
        Holidays.upcoming(from: Date(), count: 1).first
    }

    private var recent: [Profile] {
        Array(profiles.items.prefix(3))
    }

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                NavigationLink { ScanView() } label: {
                    heroCard
                }
                .buttonStyle(.plain)

                SectionLabel("工具")
                LazyVGrid(columns: columns, spacing: 12) {
                    NavigationLink { ProfilesView() } label: {
                        ToolTile(emoji: "🗂️", title: "设备档案",
                                 subtitle: "\(profiles.items.count) 台已记录",
                                 tint: T.purple)
                    }
                    .buttonStyle(.plain)

                    NavigationLink { GifView() } label: {
                        ToolTile(emoji: "🎞️", title: "视频转 GIF",
                                 subtitle: "选段 · 调帧率",
                                 tint: T.orange)
                    }
                    .buttonStyle(.plain)

                    NavigationLink { HolidayView() } label: {
                        ToolTile(emoji: "📅", title: "节日日历",
                                 subtitle: nextFestival.map { "下一个 \($0.name)" } ?? "全年节日",
                                 tint: T.strong)
                    }
                    .buttonStyle(.plain)

                    NavigationLink { SettingsView() } label: {
                        ToolTile(emoji: "⚙️", title: "设置",
                                 subtitle: settings.appearance.label,
                                 tint: T.accent)
                    }
                    .buttonStyle(.plain)
                }

                if !recent.isEmpty {
                    SectionLabel("最近记录", trailing: "\(profiles.items.count) 台")
                    VStack(spacing: 10) {
                        ForEach(recent) { profile in
                            NavigationLink {
                                DeviceView(address: profile.address,
                                           name: profile.title,
                                           kind: DeviceKind.from(profile.kind))
                            } label: {
                                ProfileRow(profile: profile)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let festival = nextFestival {
                    SectionLabel("下一个节日")
                    Card {
                        HStack(spacing: 14) {
                            EmojiBadge(festival.emoji, size: 46, tint: T.strong)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(festival.name).font(.system(size: 16, weight: .semibold))
                                Text("\(festival.dateText) · \(festival.weekdayText) · \(festival.note)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(spacing: 0) {
                                Text("\(max(0, festival.daysFrom(Date())))")
                                    .font(.system(size: 22, weight: .bold, design: .rounded))
                                    .foregroundStyle(T.accent)
                                Text("天后").font(.system(size: 10)).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Text("蓝牙扫描、设备档案、视频转 GIF、节日日历，全部在本地完成，不上传任何数据。")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 4)
                    .padding(.horizontal, 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .background(T.page)
        .navigationTitle("随身工具")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack { SettingsView() }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(greeting)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
            Text("今天想做点什么")
                .font(.system(size: 24, weight: .bold))
        }
        .padding(.top, 6)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 6 { return "夜深了" }
        if hour < 11 { return "早上好" }
        if hour < 14 { return "中午好" }
        if hour < 18 { return "下午好" }
        return "晚上好"
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                EmojiBadge("📡", size: 40, tint: .white)
                Spacer()
                Text("BLE")
                    .font(.system(size: 10, weight: .bold))
                    .kerning(1)
                    .foregroundStyle(.white.opacity(0.75))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("扫描周边蓝牙")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                Text("看信号、猜类型、读服务，一键存进档案")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.82))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(T.hero, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct ToolTile: View {
    let emoji: String
    let title: String
    let subtitle: String
    var tint: Color = T.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            EmojiBadge(emoji, size: 38, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(T.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct ProfileRow: View {
    let profile: Profile

    var body: some View {
        Card(padding: 14) {
            HStack(spacing: 12) {
                EmojiBadge(DeviceKind.from(profile.kind).emoji, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(profile.title)
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(1)
                        if profile.favorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(T.fair)
                        }
                    }
                    Text(DeviceKind.from(profile.kind).label + " · " + shortAddress(profile.address))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

func shortAddress(_ address: String) -> String {
    String(address.prefix(8)).uppercased()
}
