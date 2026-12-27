import Foundation

enum Lunar {
    static var zone: TimeZone { TimeZone(identifier: "Asia/Shanghai") ?? .current }

    static var chinese: Calendar {
        var calendar = Calendar(identifier: .chinese)
        calendar.timeZone = zone
        return calendar
    }

    static var gregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    static func day(_ date: Date) -> (month: Int, day: Int, leap: Bool) {
        let c = chinese.dateComponents([.month, .day, .isLeapMonth], from: date)
        return (c.month ?? 0, c.day ?? 0, c.isLeapMonth ?? false)
    }

    /// 农历正月初一
    static func newYear(_ lunarYear: Int) -> Date? {
        var comps = DateComponents()
        comps.year = lunarYear
        comps.month = 1
        comps.day = 1
        guard var date = gregorian.date(from: comps) else { return nil }
        for _ in 0..<80 {
            let d = day(date)
            if d.month == 1 && d.day == 1 && !d.leap { return date }
            guard let next = gregorian.date(byAdding: .day, value: 1, to: date) else { return nil }
            date = next
        }
        return nil
    }

    /// 该农历年 12 个非闰月的初一
    static func monthStarts(_ lunarYear: Int) -> [Date] {
        guard var date = newYear(lunarYear) else { return [] }
        var starts: [Date] = []
        var guardCount = 0
        while starts.count < 12 && guardCount < 420 {
            let d = day(date)
            if d.day == 1 && !d.leap { starts.append(date) }
            guard let next = gregorian.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
            guardCount += 1
        }
        return starts
    }

    static func date(lunarYear: Int, month: Int, day: Int) -> Date? {
        let starts = monthStarts(lunarYear)
        guard month >= 1, month <= starts.count else { return nil }
        return gregorian.date(byAdding: .day, value: day - 1, to: starts[month - 1])
    }

    /// 农历年的年份数字：春节之后算新年
    static func year(of date: Date) -> Int {
        let gy = gregorian.component(.year, from: date)
        if let ny = newYear(gy - 1), date >= ny {
            if let nyThis = newYear(gy), date < nyThis { return gy - 1 }
            return gy
        }
        return gy - 1
    }
}

struct Festival: Identifiable {
    let date: Date
    let name: String
    let emoji: String
    let note: String
    let isLunar: Bool
    var isHoliday: Bool = false

    var id: String { "\(name)-\(date.timeIntervalSince1970)" }

    func daysFrom(_ today: Date) -> Int {
        let cal = Lunar.gregorian
        let a = cal.startOfDay(for: today)
        let b = cal.startOfDay(for: date)
        return cal.dateComponents([.day], from: a, to: b).day ?? 0
    }

    var dateText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.timeZone = Lunar.zone
        f.dateFormat = "M 月 d 日"
        return f.string(from: date)
    }

    var weekdayText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.timeZone = Lunar.zone
        f.dateFormat = "EEE"
        return f.string(from: date)
    }
}

enum Holidays {
    /// 农历节日清单：月份 / 日 / 名称 / emoji / 说明 / 是否法定假
    private static let lunarItems: [(month: Int, day: Int, name: String, emoji: String, note: String, holiday: Bool)] = [
        (1, 1, "春节", "🧨", "农历新年", true),
        (1, 15, "元宵节", "🏮", "正月十五闹花灯", false),
        (2, 2, "龙抬头", "🐉", "二月二", false),
        (5, 5, "端午节", "🍃", "粽子与龙舟", true),
        (7, 7, "七夕节", "💞", "牛郎织女", false),
        (7, 15, "中元节", "🕯️", "祭祖", false),
        (8, 15, "中秋节", "🌕", "月饼与团圆", true),
        (9, 9, "重阳节", "⛰️", "登高敬老", false),
        (12, 8, "腊八节", "🥣", "腊八粥", false),
        (12, 23, "小年", "🍬", "北方小年", false)
    ]

    /// 取某个「公历年」的全部节日：公历节日 + 落在这一年的农历节日 + 浮动节日 + 清明。
    /// 农历节日按农历年推算，再用公历年份过滤，腊月 / 正月的节日就不会跑到别的年份去。
    static func all(in year: Int) -> [Festival] {
        var list: [Festival] = []
        let cal = Lunar.gregorian

        func fixed(_ month: Int, _ day: Int, _ name: String, _ emoji: String, _ note: String, holiday: Bool = false) {
            var comps = DateComponents()
            comps.year = year
            comps.month = month
            comps.day = day
            if let d = cal.date(from: comps) {
                list.append(Festival(date: d, name: name, emoji: emoji, note: note, isLunar: false, isHoliday: holiday))
            }
        }

        // 公历
        fixed(1, 1, "元旦", "🎊", "新的一年开始", holiday: true)
        fixed(2, 14, "情人节", "💗", "玫瑰与巧克力")
        fixed(3, 8, "妇女节", "🌷", "致敬女性")
        fixed(3, 12, "植树节", "🌳", "种一棵树")
        fixed(4, 1, "愚人节", "🃏", "玩笑适可而止")
        fixed(5, 1, "劳动节", "🛠️", "五天小长假", holiday: true)
        fixed(5, 4, "青年节", "🔥", "少年心气")
        fixed(6, 1, "儿童节", "🎈", "谁还不是个孩子")
        fixed(7, 1, "建党节", "🚩", "七一")
        fixed(8, 1, "建军节", "🎖️", "八一")
        fixed(9, 10, "教师节", "📚", "记得问候老师")
        fixed(10, 1, "国庆节", "🇨🇳", "黄金周", holiday: true)
        fixed(12, 24, "平安夜", "🍎", "苹果与彩灯")
        fixed(12, 25, "圣诞节", "🎄", "冬日暖灯")

        // 农历：跨 year-1 / year / year+1 三个农历年，只保留公历年份等于 year 的
        for lunarYear in [year - 1, year, year + 1] {
            for item in lunarItems {
                guard let d = Lunar.date(lunarYear: lunarYear, month: item.month, day: item.day) else { continue }
                guard cal.component(.year, from: d) == year else { continue }
                list.append(Festival(date: d,
                                     name: item.name,
                                     emoji: item.emoji,
                                     note: item.note,
                                     isLunar: true,
                                     isHoliday: item.holiday))
            }
        }

        // 浮动：母亲节（5 月第二个周日）、父亲节（6 月第三个周日）、感恩节（11 月第四个周四）
        list.append(contentsOf: floating(year: year))
        list.append(contentsOf: qingming(year: year))

        return dedupeAndSort(list)
    }

    /// 同名同日的去重 + 按日期升序
    private static func dedupeAndSort(_ list: [Festival]) -> [Festival] {
        var seen = Set<String>()
        var unique: [Festival] = []
        for item in list.sorted(by: { $0.date < $1.date }) {
            if seen.insert(item.id).inserted {
                unique.append(item)
            }
        }
        return unique
    }

    private static func floating(year: Int) -> [Festival] {
        var result: [Festival] = []
        let cal = Lunar.gregorian

        func nth(_ month: Int, weekday: Int, n: Int, _ name: String, _ emoji: String, _ note: String) {
            var comps = DateComponents()
            comps.year = year
            comps.month = month
            comps.day = 1
            guard let first = cal.date(from: comps) else { return }
            let firstWeekday = cal.component(.weekday, from: first)
            var offset = (weekday - firstWeekday + 7) % 7
            offset += (n - 1) * 7
            if let d = cal.date(byAdding: .day, value: offset, to: first) {
                result.append(Festival(date: d, name: name, emoji: emoji, note: note, isLunar: false))
            }
        }

        nth(5, weekday: 1, n: 2, "母亲节", "💐", "给妈妈打个电话")
        nth(6, weekday: 1, n: 3, "父亲节", "👔", "陪爸爸吃顿饭")
        nth(11, weekday: 5, n: 4, "感恩节", "🦃", "第四个星期四")
        return result
    }

    private static func qingming(year: Int) -> [Festival] {
        // 清明：4 月 4 日或 5 日，用常用近似公式
        let y = year % 100
        let day = Int(floor(Double(y) * 0.2422 + 4.81)) - Int(floor(Double(y) / 4))
        var comps = DateComponents()
        comps.year = year
        comps.month = 4
        comps.day = min(max(day, 4), 5)
        guard let d = Lunar.gregorian.date(from: comps) else { return [] }
        return [Festival(date: d, name: "清明节", emoji: "🌿", note: "扫墓踏青", isLunar: true, isHoliday: true)]
    }

    static func upcoming(from today: Date, count: Int = 60) -> [Festival] {
        let cal = Lunar.gregorian
        let start = cal.startOfDay(for: today)
        let year = cal.component(.year, from: start)

        var pool = all(in: year) + all(in: year + 1)
        pool = pool.filter { cal.startOfDay(for: $0.date) >= start }
        return Array(dedupeAndSort(pool).prefix(count))
    }
}
