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
    @EnvironmentObject private var settings: SettingsStore
    @State private var showSettings = false

    private var nextFestival: Festival? {
        Holidays.upcoming(from: Date(), count: 1).first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: M.gap) {
                header
                heroCTA
                toolStrip

                if let festival = nextFestival {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel("下一个节日", trailing: "全部")
                        NavigationLink { HolidayView() } label: {
                            FestivalCard(festival: festival)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text("证件扫描、图片转 PDF、视频转 GIF、节日日历，全部在本机完成，不联网。")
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

    // 页头：问候语小字 + 主标题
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

    // 主行动：证件扫描，通栏卡片 + 两个统计
    private var heroCTA: some View {
        NavigationLink { ScanDocView() } label: {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("扫描文档做 PDF")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(.white)
                        Text("自动找边、透视拉正、四档滤镜，直接出文件")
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
                    StatChip(value: "4", unit: "个工具")
                    Rectangle()
                        .fill(.white.opacity(0.22))
                        .frame(width: 1, height: 22)
                    StatChip(value: "0", unit: "次上传")
                    Spacer()
                }
            }
            .padding(18)
            .background(T.hero, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // 工具区：2×2 紧凑格子
    private var toolStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel("工具")

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)], spacing: 10) {
                NavigationLink { PdfView() } label: {
                    CompactTile(emoji: "📄", title: "图片转 PDF", caption: "排序 · 重命名", tint: T.accent)
                }
                .buttonStyle(.plain)

                NavigationLink { GifView() } label: {
                    CompactTile(emoji: "🎞️", title: "视频转 GIF", caption: "截段 · 帧率", tint: T.orange)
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
