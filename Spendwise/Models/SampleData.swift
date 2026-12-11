import Foundation
import SwiftData

enum SampleData {
    @MainActor
    static func ensureDefaultCategories(in context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<BudgetCategory>())) ?? 0
        guard existing == 0 else { return }
        for (index, item) in BudgetCategory.defaults.enumerated() {
            context.insert(BudgetCategory(name: item.0, symbol: item.1, colorHex: item.2, monthlyBudget: item.3, sortOrder: index))
        }
    }

    /// Two months of believable student finances for demos and previews.
    @MainActor
    static func insertDemoTransactions(into context: ModelContext, now: Date = .now) {
        ensureDefaultCategories(in: context)
        let categories = (try? context.fetch(FetchDescriptor<BudgetCategory>())) ?? []
        func cat(_ name: String) -> BudgetCategory? { categories.first { $0.name == name } }

        func d(_ text: String) -> Decimal { Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? 0 }
        let calendar = Calendar.current
        let thisMonth = BudgetMath.month(containing: now, calendar: calendar).start
        let lastMonth = calendar.date(byAdding: .month, value: -1, to: thisMonth) ?? thisMonth

        let recurring: [(String, Decimal, String, Int, Bool)] = [
            ("Paycheck", 1450, "Other", 1, false),
            ("Paycheck", 1450, "Other", 15, false),
            ("Rent", 950, "Rent", 1, true),
            ("Spotify", d("11.99"), "Subscriptions", 3, true),
            ("iCloud+", d("2.99"), "Subscriptions", 5, true),
            ("Phone bill", 45, "Other", 12, true),
        ]
        let variable: [(String, Decimal, String, Int)] = [
            ("Trader Joe's", d("64.18"), "Groceries", 2), ("Chipotle", d("12.85"), "Dining", 3), ("Gas", d("38.40"), "Transport", 4),
            ("Kroger", d("82.37"), "Groceries", 8), ("Coffee", d("5.75"), "Dining", 9), ("Uber", d("18.20"), "Transport", 10),
            ("Target", d("46.99"), "Shopping", 11), ("Halal Guys", d("14.50"), "Dining", 13), ("Pharmacy", d("22.10"), "Health", 14),
            ("Costco", d("121.45"), "Groceries", 17), ("Movie night", d("27.00"), "Shopping", 18), ("Gas", d("41.12"), "Transport", 20),
            ("Pizza", d("23.60"), "Dining", 21), ("Aldi", d("54.30"), "Groceries", 24), ("Coffee", d("6.25"), "Dining", 26),
        ]

        func add(_ title: String, _ amount: Decimal, _ isExpense: Bool, _ monthStart: Date, _ day: Int, _ category: BudgetCategory?) {
            let date = calendar.date(byAdding: DateComponents(day: day - 1, hour: 12), to: monthStart) ?? monthStart
            let tx = LedgerEntry(title: title, amount: amount, isExpense: isExpense, date: date)
            context.insert(tx)
            category?.transactions.append(tx)
        }

        let today = calendar.component(.day, from: now)
        for (monthStart, isCurrent) in [(lastMonth, false), (thisMonth, true)] {
            for r in recurring where !isCurrent || r.3 <= today {
                add(r.0, r.1, r.4, monthStart, r.3, cat(r.2))
            }
            for v in variable where !isCurrent || v.3 <= today {
                // Make last month a bit more expensive so the comparison card has something to say.
                let amount = isCurrent ? v.1 : (v.1 * d("1.15")).rounded(2)
                add(v.0, amount, true, monthStart, v.3, cat(v.2))
            }
        }

    }

    @MainActor
    static var previewContainer: ModelContainer {
        let container = try! ModelContainer(
            for: LedgerEntry.self, BudgetCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        insertDemoTransactions(into: container.mainContext)
        return container
    }
}
