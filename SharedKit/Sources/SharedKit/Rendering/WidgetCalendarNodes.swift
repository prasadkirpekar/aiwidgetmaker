import SwiftUI
import WidgetKit

extension DeclarativeWidgetView {
    func highlightedDaySet(for key: String?) -> Set<Int> {
        guard let key else { return [] }
        let nums = snapshot.numberArrays[key] ?? []
        return Set(nums.map { Int($0.rounded()) })
    }

    @ViewBuilder
    func weekStripView(highlightedKey: String?, color: ColorToken?) -> some View {
        let cal = Calendar.current
        let now = Date()
        let todayDay = cal.component(.day, from: now)
        let weekInterval = cal.dateInterval(of: .weekOfYear, for: now)
        let start = weekInterval?.start ?? now
        let days = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        let highlights = highlightedDaySet(for: highlightedKey)
        let accent = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
        let symbols = ["S", "M", "T", "W", "T", "F", "S"]

        HStack(spacing: 4) {
            ForEach(Array(days.enumerated()), id: \.offset) { _, date in
                let dayNum = cal.component(.day, from: date)
                let weekdayIdx = max(1, min(7, cal.component(.weekday, from: date)))
                let isToday = cal.isDateInToday(date)
                let isHighlighted = highlights.contains(dayNum)
                VStack(spacing: 3) {
                    Text(symbols[weekdayIdx - 1])
                        .font(widgetFont(size: 11, weight: .medium))
                        .opacity(0.65)
                    Text("\(dayNum)")
                        .font(widgetFont(size: 12, weight: isToday ? .bold : .semibold))
                        .monospacedDigit()
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(isToday ? accent : (isHighlighted ? accent.opacity(0.24) : Color.clear)))
                        .foregroundStyle(isToday ? BrandSurface.contrastingInk(for: color ?? spec.accentColor ?? .blue, isLightCanvas: isLightCanvas) : colors.ink)
                    Circle()
                        .fill(isHighlighted && !isToday ? accent : (dayNum == todayDay ? accent.opacity(0.5) : Color.clear))
                        .frame(width: 4, height: 4)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    func twoWeekStripView(highlightedKey: String?, color: ColorToken?) -> some View {
        let cal = Calendar.current
        let now = Date()
        let weekInterval = cal.dateInterval(of: .weekOfYear, for: now)
        let start = weekInterval?.start ?? now
        let days = (0..<14).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
        let highlights = highlightedDaySet(for: highlightedKey)
        let accent = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
        let symbols = ["S", "M", "T", "W", "T", "F", "S"]
        let monthTitle = now.formatted(.dateTime.month(.abbreviated).year())

        VStack(alignment: .leading, spacing: 2) {
            Text(monthTitle)
                .font(widgetFont(size: 11 * fontScale, weight: .bold))
                .foregroundStyle(accent)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 1) {
                ForEach(Array(symbols.enumerated()), id: \.offset) { _, sym in
                    Text(sym)
                        .font(widgetFont(size: 11, weight: .medium))
                        .opacity(0.6)
                        .frame(maxWidth: .infinity)
                        .frame(height: 12)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, date in
                    let dayNum = cal.component(.day, from: date)
                    let isToday = cal.isDateInToday(date)
                    let marked = highlights.contains(dayNum)
                    Text("\(dayNum)")
                        .font(widgetFont(size: 11, weight: isToday ? .bold : .medium))
                        .monospacedDigit()
                        .frame(maxWidth: .infinity, minHeight: 17)
                        .background(Circle().fill(isToday ? accent : (marked ? accent.opacity(0.24) : Color.clear)))
                        .foregroundStyle(isToday ? BrandSurface.contrastingInk(for: color ?? spec.accentColor ?? .blue, isLightCanvas: isLightCanvas) : colors.ink)
                }
            }
        }
    }

    @ViewBuilder
    func miniCalendarView(highlightedKey: String?, color: ColorToken?) -> some View {
        let cal = Calendar.current
        let now = Date()
        let todayDay = cal.component(.day, from: now)
        let highlights = highlightedDaySet(for: highlightedKey)
        let accent = resolveColor(color ?? spec.accentColor, fallback: spec.surfaceTheme == .adaptive ? Color(hex: 0x2563EB) : colors.ink)
        let comps = cal.dateComponents([.year, .month], from: now)
        let monthStart = cal.date(from: comps) ?? now
        let daysInMonth = cal.range(of: .day, in: .month, for: monthStart)?.count ?? 30
        let firstWeekday = cal.component(.weekday, from: monthStart) // 1 = Sun
        let leadingEmpty = (firstWeekday - 1)
        let cells: [Int?] = Array(repeating: nil, count: leadingEmpty) + (1...daysInMonth).map { Optional($0) }
        let monthTitle = now.formatted(.dateTime.month(.abbreviated).year())

        VStack(alignment: .leading, spacing: 4) {
            Text(monthTitle)
                .font(widgetFont(size: 11 * fontScale, weight: .bold))
                .foregroundStyle(accent)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 3) {
                ForEach(Array(cells.prefix(42).enumerated()), id: \.offset) { _, day in
                    if let day {
                        let isToday = day == todayDay
                        let marked = highlights.contains(day)
                        Text("\(day)")
                            .font(widgetFont(size: 11, weight: isToday ? .bold : .medium))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: 16)
                            .background(Circle().fill(isToday ? accent : (marked ? accent.opacity(0.24) : Color.clear)))
                            .foregroundStyle(isToday ? BrandSurface.contrastingInk(for: color ?? spec.accentColor ?? .blue, isLightCanvas: isLightCanvas) : colors.ink)
                    } else {
                        Text(" ").font(widgetFont(size: 11, weight: .regular)).frame(minHeight: 16)
                    }
                }
            }
        }
    }
}
