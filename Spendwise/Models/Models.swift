import Foundation
import SwiftData

@Model
final class BudgetCategory {
    var name: String
    var symbol: String
    var colorHex: String
    /// nil means no budget for this category.
    var monthlyBudget: Decimal?
    var sortOrder: Int

    @Relationship(deleteRule: .nullify, inverse: \LedgerEntry.category)
    var transactions: [LedgerEntry] = []

    init(name: String, symbol: String, colorHex: String, monthlyBudget: Decimal? = nil, sortOrder: Int = 0) {
        self.name = name
        self.symbol = symbol
        self.colorHex = colorHex
        self.monthlyBudget = monthlyBudget
        self.sortOrder = sortOrder
    }
}

@Model
final class LedgerEntry {
    var title: String
    var amount: Decimal
    var isExpense: Bool
    var date: Date
    var note: String
    var category: BudgetCategory?
    var createdAt: Date

    init(title: String, amount: Decimal, isExpense: Bool, date: Date, note: String = "") {
        self.title = title
        self.amount = amount
        self.isExpense = isExpense
        self.date = date
        self.note = note
        self.createdAt = .now
    }

    var entry: Entry {
        Entry(amount: amount, isExpense: isExpense, date: date, category: category?.name)
    }
}

extension BudgetCategory {
    static let defaults: [(String, String, String, Decimal?)] = [
        ("Groceries", "cart.fill", "#16a34a", 350),
        ("Dining", "fork.knife", "#f97316", 150),
        ("Transport", "car.fill", "#2563eb", 120),
        ("Rent", "house.fill", "#7c3aed", nil),
        ("Shopping", "bag.fill", "#db2777", 100),
        ("Subscriptions", "play.rectangle.fill", "#0891b2", 40),
        ("Health", "heart.fill", "#dc2626", nil),
        ("Other", "square.grid.2x2.fill", "#64748b", nil),
    ]
}
