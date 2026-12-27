import SwiftUI

struct HolidayView: View {
    @State private var showAll = false

    private var festivals: [Festival] {
        Holidays.upcoming(from: Date(), count: showAll ? 200 : 40)
    }

    private var grouped: [(String, [Festival])] {
        var order: [String] = []
        var buckets: [String: [Festival]] = [:]
        let cal = Lunar.gregorian
        for item in festivals {
            let year = cal.component(.year, from: item.date)
            let month = cal.component(.month, from: item.date)
            let key = "\(year) 年 \(month) 月"
            if buckets[key] == nil {
                order.append(key)
                buckets[key] = []
            }
            buckets[key]?.append(item)
        }
        return order.map { ($0, buckets[$0] ?? []) }
    }

    var body: some View {
        List {
            if let next = festivals.first {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            EmojiBadge(next.emoji, size: 46, tint: T.strong)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(next.name).font(.system(size: 17, weight: .bold))
                                Text("\(next.dateText) · \(next.weekdayText)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(spacing: 0) {
                                Text("\(max(0, next.daysFrom(Date())))")
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .foregroundStyle(T.accent)
                                Text("天后").font(.system(size: 10)).foregroundStyle(.secondary)
                            }
                        }
                        Text(next.note)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: M.screen, bottom: 8, trailing: M.screen))
                } header: {
                    Text("最近的一个")
                        .font(.system(size: 11, weight: .semibold))
                }
            }

            ForEach(grouped, id: \.0) { group in
                Section {
                    ForEach(group.1) { item in
                        HStack(spacing: 12) {
                            EmojiBadge(item.emoji, size: 34, tint: item.isHoliday ? T.strong : T.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(item.name).font(.system(size: 14, weight: .medium))
                                    if item.isLunar {
                                        Pill("农历", color: T.purple)
                                    }
                                }
                                Text("\(item.dateText) · \(item.weekdayText) · \(item.note)")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text(item.daysFrom(Date()) == 0 ? "今天" : "\(item.daysFrom(Date())) 天")
                                .font(.system(size: 11, design: .rounded))
                                .foregroundStyle(item.daysFrom(Date()) <= 7 ? T.accent : Color.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    Text(group.0)
                }
            }

            Section {
                Button(showAll ? "只看最近 40 个" : "展开全年") {
                    withAnimation { showAll.toggle() }
                }
                .font(.system(size: 13))
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("节日日历")
        .navigationBarTitleDisplayMode(.inline)
    }
}
