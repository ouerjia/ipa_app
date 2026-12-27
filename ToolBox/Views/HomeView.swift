import SwiftUI

// MARK: - 布局尺度：全局只用这一套数字

enum M {
    static let screen: CGFloat = 16
    static let gap: CGFloat = 22
    static let cardRadius: CGFloat = 18
    static let innerRadius: CGFloat = 12
    static let cardPadding: CGFloat = 16
    static let rowHeight: CGFloat = 52
}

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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: M.gap) {
                header
                heroCTA
                toolStrip

                if !recent.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("最近记录", trailing: "共 \(profiles.items.count) 台")
                        Card(padding: 0) {
                            VStack(spacing: 0) {
                                ForEach(Array(recent.enumerated()), id: \.element.id) { index, profile in
                                    NavigationLink {
                                        DeviceView(address: profile.address,
                                                   name: profile.title,
                                                   kind: DeviceKind.from(profile.kind))
                                    } label: {
                                        RecentRow(profile: profile)
                                    }
                                    .buttonStyle(.plain)
                                    if index < recent.count - 1 {
                                        Divider().padding(.leading, 62)
                                    }
                                }
                            }
                        }
                    }
                }

                if let festival = nextFestival {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("下一个节日", trailing: "全部")
                        NavigationLink { HolidayView() } label: {
                            FestivalCard(festival: festival)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("蓝牙扫描、设备档案、视频转 GIF、节日日历，全部在本机完成，不联网。")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 2)
            }
            .padding(.horizontal, M.screen)
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .background(T.page)
        .navigationTitle("随身工具")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(T.accent)
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            NavigationStack { SettingsView() }
        }
    }

    // 页头：问候语小字 + 主标题，右侧不再放重复入口
    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(greeting + "，今天")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            Text("想做点什么")
                .font(.system(size: 28, weight: .bold))
                .tracking(-0.4)
        }
        .padding(.top, 8)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 6 { return "夜深了" }
        if hour < 11 { return "早上好" }
        if hour < 14 { return "中午好" }
        if hour < 18 { return "下午好" }
        return "晚上好"
    }

    // 主行动：一张通栏卡片，左文右箭头，下方带两个统计
    private var heroCTA: some View {
        NavigationLink { ScanView() } label: {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("扫描周边蓝牙")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(.white)
                        Text("看信号、认类型、读服务，一键归档")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    Spacer(minLength: 12)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(.white.opacity(0.18), in: Circle())
                }

                HStack(spacing: 18) {
                    StatChip(value: "\(profiles.items.count)", unit: "台已归档")
                    Rectangle()
                        .fill(.white.opacity(0.22))
                        .frame(width: 1, height: 22)
                    StatChip(value: "\(profiles.items.filter { $0.favorite }.count)", unit: "台星标")
                    Spacer()
                }
            }
            .padding(18)
            .background(T.hero, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // 工具区：2×2 紧凑格子，四项权重一致但不抢主行动
    private var toolStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("工具")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)], spacing: 10) {
                NavigationLink { ProfilesView() } label: {
                    CompactTile(emoji: "🗂️", title: "设备档案", caption: "本地记录与导出", tint: T.purple)
                }
                .buttonStyle(.plain)

                NavigationLink { GifView() } label: {
                    CompactTile(emoji: "🎞️", title: "视频转 GIF", caption: "截段 · 调帧率", tint: T.orange)
                }
                .buttonStyle(.plain)

                NavigationLink { PdfView() } label: {
                    CompactTile(emoji: "📄", title: "图片转 PDF", caption: "排序 · 旋转 · 重命名", tint: T.accent)
                }
                .buttonStyle(.plain)

                NavigationLink { ScanDocView() } label: {
                    CompactTile(emoji: "🧾", title: "证件扫描", caption: "拉正 · 滤镜 · 出 PDF", tint: T.strong)
                }
                .buttonStyle(.plain)

                NavigationLink { PythonRefView() } label: {
                    CompactTile(emoji: "🐍", title: "Python 速查", caption: "语法 · 片段 · 自建", tint: T.accentLight)
                }
                .buttonStyle(.plain)

                NavigationLink { HolidayView() } label: {
                    CompactTile(emoji: "📅", title: "节日日历", caption: nextFestival.map { "下一个 \($0.name)" } ?? "全年节日",
                                tint: T.fair)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct StatChip: View {
    let value: String
    let unit: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(unit)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.72))
        }
    }
}

struct CompactTile: View {
    let emoji: String
    let title: String
    let caption: String
    var tint: Color = T.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(emoji)
                .font(.system(size: 17))
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.13),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(caption)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(T.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct RecentRow: View {
    let profile: Profile

    var body: some View {
        HStack(spacing: 12) {
            EmojiBadge(DeviceKind.from(profile.kind).emoji, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(profile.title)
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(1)
                    if profile.favorite {
                        Image(systemName: "star.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(T.fair)
                    }
                }
                Text("\(DeviceKind.from(profile.kind).label) · \(shortAddress(profile.address))")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .frame(height: M.rowHeight)
        .contentShape(Rectangle())
    }
}

struct FestivalCard: View {
    let festival: Festival

    var body: some View {
        Card(padding: 14) {
            HStack(spacing: 14) {
                EmojiBadge(festival.emoji, size: 44, tint: T.strong)
                VStack(alignment: .leading, spacing: 3) {
                    Text(festival.name)
                        .font(.system(size: 15, weight: .semibold))
                    Text("\(festival.dateText) · \(festival.weekdayText) · \(festival.note)")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                VStack(spacing: -2) {
                    Text("\(max(0, festival.daysFrom(Date())))")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(T.accent)
                    Text("天后")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

func shortAddress(_ address: String) -> String {
    String(address.prefix(8)).uppercased()
}
