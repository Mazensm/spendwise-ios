import Foundation

/// A transaction reduced to what the math needs. Amounts are always positive; `isExpense`
/// says which way the money moved. `Decimal` (never `Double`) so cents never drift.
struct Entry: Equatable {
    let amount: Decimal
    let isExpense: Bool
    let date: Date
    let category: String?
}

struct CategoryTotal: Identifiable, Equatable {
    let category: String
    let total: Decimal
    let share: Double
    var id: String { category }
}

enum BudgetStatus: Equatable {
    case onTrack
    case atRisk(projected: Decimal)
    case over(by: Decimal)
}

struct DailyTotal: Identifiable, Equatable {
    let day: Date
    let total: Decimal
    var id: Date { day }
}

struct MonthSummary: Equatable {
    let income: Decimal
    let spent: Decimal
    var net: Decimal { income - spent }
    /// Fraction of income kept, nil when there's no income.
    var savingsRate: Double? {
        guard income > 0 else { return nil }
        return (net / income).doubleValue
    }
}

enum BudgetMath {
    static func month(containing date: Date, calendar: Calendar = .current) -> DateInterval {
        calendar.dateInterval(of: .month, for: date) ?? DateInterval(start: date, duration: 0)
    }

    static func entries(_ entries: [Entry], in interval: DateInterval) -> [Entry] {
        entries.filter { $0.date >= interval.start && $0.date < interval.end }
    }

    static func summary(_ entries: [Entry]) -> MonthSummary {
        MonthSummary(
            income: entries.filter { !$0.isExpense }.reduce(Decimal(0)) { $0 + $1.amount },
            spent: entries.filter(\.isExpense).reduce(Decimal(0)) { $0 + $1.amount }
        )
    }

    /// Spending per category, largest first. Uncategorized spending is grouped as "Other".
    static func byCategory(_ entries: [Entry]) -> [CategoryTotal] {
        let expenses = entries.filter(\.isExpense)
        let total = expenses.reduce(Decimal(0)) { $0 + $1.amount }
        guard total > 0 else { return [] }
        let grouped = Dictionary(grouping: expenses) { $0.category ?? "Other" }
        return grouped
            .map { name, items in
                let sum = items.reduce(Decimal(0)) { $0 + $1.amount }
                return CategoryTotal(category: name, total: sum, share: (sum / total).doubleValue)
            }
            .sorted { $0.total != $1.total ? $0.total > $1.total : $0.category < $1.category }
    }

    /// Projects month-end spending from the pace so far and compares it with the budget.
    ///
    /// Example: $300 spent by day 10 of a 30 day month projects to $900. Against a $1,000
    /// budget that's on track; against $800 it's at risk.
    static func status(spent: Decimal, budget: Decimal, on date: Date, calendar: Calendar = .current) -> BudgetStatus {
        if spent > budget { return .over(by: spent - budget) }
        let interval = month(containing: date, calendar: calendar)
        let daysInMonth = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        let dayOfMonth = max(1, (calendar.dateComponents([.day], from: interval.start, to: date).day ?? 0) + 1)
        let projected = (spent / Decimal(dayOfMonth) * Decimal(daysInMonth)).rounded(2)
        return projected > budget ? .atRisk(projected: projected) : .onTrack
    }

    /// Daily spending for every day of the month up to `through`, including zero days,
    /// so charts don't skip dates.
    static func dailySpending(_ entries: [Entry], month: DateInterval, through: Date, calendar: Calendar = .current) -> [DailyTotal] {
        var totals: [Date: Decimal] = [:]
        for e in entries where e.isExpense {
            totals[calendar.startOfDay(for: e.date), default: 0] += e.amount
        }
        var result: [DailyTotal] = []
        var day = month.start
        let last = min(calendar.startOfDay(for: through), month.end)
        while day <= last && day < month.end {
            result.append(DailyTotal(day: day, total: totals[day] ?? 0))
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    /// Percentage change in spending versus the previous month. nil when last month had none.
    static func monthOverMonthChange(current: Decimal, previous: Decimal) -> Double? {
        guard previous > 0 else { return nil }
        return ((current - previous) / previous).doubleValue
    }
}

extension Decimal {
    var doubleValue: Double { NSDecimalNumber(decimal: self).doubleValue }

    func rounded(_ scale: Int, _ mode: NSDecimalNumber.RoundingMode = .bankers) -> Decimal {
        var input = self
        var output = Decimal()
        NSDecimalRound(&output, &input, scale, mode)
        return output
    }
}
