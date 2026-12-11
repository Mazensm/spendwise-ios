import SwiftData
import SwiftUI

struct BudgetsView: View {
    @Query(sort: \BudgetCategory.sortOrder) private var categories: [BudgetCategory]
    @Query private var entries: [LedgerEntry]
    @State private var editing: BudgetCategory?

    var body: some View {
        let month = BudgetMath.month(containing: .now)
        let spending = Dictionary(
            BudgetMath.byCategory(BudgetMath.entries(entries.map(\.entry), in: month)).map { ($0.category, $0.total) },
            uniquingKeysWith: +
        )
        let budgeted = categories.filter { $0.monthlyBudget != nil }
        let unbudgeted = categories.filter { $0.monthlyBudget == nil }
        let totalBudget = budgeted.compactMap(\.monthlyBudget).reduce(Decimal(0), +)
        let totalSpent = budgeted.reduce(Decimal(0)) { $0 + (spending[$1.name] ?? 0) }

        NavigationStack {
            List {
                if !budgeted.isEmpty {
                    Section {
                        BudgetRow(name: "All budgets", symbol: "sum", colorHex: "#4f46e5", spent: totalSpent, budget: totalBudget)
                    }
                }
                Section("Budgets") {
                    ForEach(budgeted) { cat in
                        Button { editing = cat } label: {
                            BudgetRow(name: cat.name, symbol: cat.symbol, colorHex: cat.colorHex, spent: spending[cat.name] ?? 0, budget: cat.monthlyBudget ?? 0)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if !unbudgeted.isEmpty {
                    Section("No budget set") {
                        ForEach(unbudgeted) { cat in
                            Button { editing = cat } label: {
                                HStack {
                                    Label(cat.name, systemImage: cat.symbol)
                                    Spacer()
                                    Text(Money.format(spending[cat.name] ?? 0)).foregroundStyle(.secondary).monospacedDigit()
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("Budgets")
            .sheet(item: $editing) { BudgetEditor(category: $0).presentationDetents([.height(260)]) }
        }
    }
}

struct BudgetRow: View {
    let name: String
    let symbol: String
    let colorHex: String
    let spent: Decimal
    let budget: Decimal

    var body: some View {
        let status = BudgetMath.status(spent: spent, budget: budget, on: .now)
        let progress = budget > 0 ? min(1, (spent / budget).doubleValue) : 0

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(name, systemImage: symbol).font(.body.weight(.medium))
                Spacer()
                Text("\(Money.format(spent)) of \(Money.format(budget))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: progress)
                .tint(tint(for: status))
            Text(message(for: status))
                .font(.caption)
                .foregroundStyle(tint(for: status))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func tint(for status: BudgetStatus) -> Color {
        switch status {
        case .onTrack: Color(hex: colorHex)
        case .atRisk: .orange
        case .over: .red
        }
    }

    private func message(for status: BudgetStatus) -> String {
        switch status {
        case .onTrack: "\(Money.format(max(0, budget - spent))) left"
        case .atRisk(let projected): "On pace for \(Money.format(projected))"
        case .over(let by): "\(Money.format(by)) over budget"
        }
    }
}

private struct BudgetEditor: View {
    @Bindable var category: BudgetCategory
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Monthly budget", text: $text).keyboardType(.decimalPad)
                } footer: {
                    Text("Leave empty to stop budgeting \(category.name).")
                }
            }
            .navigationTitle(category.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        category.monthlyBudget = Money.parse(text)
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let budget = category.monthlyBudget { text = NSDecimalNumber(decimal: budget).stringValue }
            }
        }
    }
}
