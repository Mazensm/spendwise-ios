import Charts
import SwiftData
import SwiftUI

struct OverviewView: View {
    @Query(sort: \LedgerEntry.date) private var all: [LedgerEntry]
    @Query(sort: \BudgetCategory.sortOrder) private var categories: [BudgetCategory]
    @State private var monthAnchor = Date.now
    @State private var selectedAngle: Double?

    private var calendar: Calendar { .current }
    private var interval: DateInterval { BudgetMath.month(containing: monthAnchor) }
    private var previousInterval: DateInterval {
        BudgetMath.month(containing: calendar.date(byAdding: .month, value: -1, to: monthAnchor) ?? monthAnchor)
    }
    private var isCurrentMonth: Bool { interval.contains(.now) }

    var body: some View {
        let entries = all.map(\.entry)
        let month = BudgetMath.entries(entries, in: interval)
        let summary = BudgetMath.summary(month)
        let previousSpent = BudgetMath.summary(BudgetMath.entries(entries, in: previousInterval)).spent
        let breakdown = BudgetMath.byCategory(month)
        let daily = BudgetMath.dailySpending(month, month: interval, through: isCurrentMonth ? .now : interval.end.addingTimeInterval(-1))
        let colors = Dictionary(categories.map { ($0.name, Color(hex: $0.colorHex)) }, uniquingKeysWith: { a, _ in a })

        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    monthSwitcher

                    HeroCard(summary: summary, change: BudgetMath.monthOverMonthChange(current: summary.spent, previous: previousSpent))

                    if breakdown.isEmpty {
                        ContentUnavailableView("No spending yet", systemImage: "sparkles", description: Text("Add an expense from the Activity tab."))
                            .padding(.vertical, 40)
                    } else {
                        Card(title: "Where it went") {
                            donut(breakdown, colors: colors, total: summary.spent)
                            VStack(spacing: 10) {
                                ForEach(breakdown.prefix(5)) { item in
                                    HStack {
                                        Circle().fill(colors[item.category] ?? .gray).frame(width: 10, height: 10)
                                        Text(item.category)
                                        Spacer()
                                        Text(item.share, format: .percent.precision(.fractionLength(0)))
                                            .foregroundStyle(.secondary)
                                            .frame(width: 44, alignment: .trailing)
                                        Text(Money.format(item.total)).monospacedDigit().frame(minWidth: 80, alignment: .trailing)
                                    }
                                    .font(.subheadline)
                                }
                            }
                        }

                        Card(title: "Daily spending") {
                            Chart(daily) { point in
                                BarMark(
                                    x: .value("Day", point.day, unit: .day),
                                    y: .value("Spent", point.total.doubleValue)
                                )
                                .foregroundStyle(Color.accentColor.gradient)
                                .cornerRadius(3)
                            }
                            .chartYAxis {
                                AxisMarks { value in
                                    AxisGridLine()
                                    AxisValueLabel {
                                        if let amount = value.as(Double.self) {
                                            Text(Money.format(Decimal(amount)))
                                        }
                                    }
                                }
                            }
                            .frame(height: 180)
                        }
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Overview")
        }
    }

    private var monthSwitcher: some View {
        HStack {
            Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(interval.start, format: .dateTime.month(.wide).year()).font(.headline)
            Spacer()
            Button { shiftMonth(1) } label: { Image(systemName: "chevron.right") }
                .disabled(isCurrentMonth)
        }
        .padding(.horizontal, 4)
    }

    private func shiftMonth(_ delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: monthAnchor) {
            withAnimation { monthAnchor = next }
        }
    }

    private func donut(_ breakdown: [CategoryTotal], colors: [String: Color], total: Decimal) -> some View {
        let selected = selectedCategory(in: breakdown)
        return Chart(breakdown) { item in
            SectorMark(
                angle: .value("Spent", item.total.doubleValue),
                innerRadius: .ratio(0.62),
                angularInset: 1.5
            )
            .cornerRadius(4)
            .foregroundStyle(colors[item.category] ?? .gray)
            .opacity(selected == nil || selected?.category == item.category ? 1 : 0.35)
        }
        .chartAngleSelection(value: $selectedAngle)
        .chartBackground { _ in
            VStack(spacing: 2) {
                Text(selected?.category ?? "Spent").font(.caption).foregroundStyle(.secondary)
                Text(Money.format(selected?.total ?? total)).font(.title3.bold().monospacedDigit())
            }
        }
        .frame(height: 220)
    }

    /// Maps the tapped angle back to a category by walking the cumulative totals.
    private func selectedCategory(in breakdown: [CategoryTotal]) -> CategoryTotal? {
        guard let selectedAngle else { return nil }
        var running = 0.0
        for item in breakdown {
            running += item.total.doubleValue
            if selectedAngle <= running { return item }
        }
        return nil
    }
}

private struct HeroCard: View {
    let summary: MonthSummary
    let change: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Spent this month").font(.subheadline).foregroundStyle(.white.opacity(0.8))
            Text(Money.format(summary.spent))
                .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
                .contentTransition(.numericText())
            if let change {
                Label(
                    "\(abs(change).formatted(.percent.precision(.fractionLength(0)))) \(change <= 0 ? "less" : "more") than last month",
                    systemImage: change <= 0 ? "arrow.down.right" : "arrow.up.right"
                )
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.white.opacity(0.18), in: Capsule())
            }
            HStack {
                metric("Income", Money.format(summary.income))
                metric("Net", Money.format(summary.net, signed: true))
                metric("Saved", summary.savingsRate.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "–")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            LinearGradient(colors: [Color.accentColor, Color.accentColor.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24)
        )
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.white.opacity(0.75))
            Text(value).font(.subheadline.bold().monospacedDigit()).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

#Preview {
    OverviewView().modelContainer(SampleData.previewContainer)
}
