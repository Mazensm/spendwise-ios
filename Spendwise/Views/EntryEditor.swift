import SwiftData
import SwiftUI

struct EntryEditor: View {
    let entry: LedgerEntry?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \BudgetCategory.sortOrder) private var categories: [BudgetCategory]

    @State private var amountText = ""
    @State private var isExpense = true
    @State private var title = ""
    @State private var date = Date.now
    @State private var note = ""
    @State private var category: BudgetCategory?
    @FocusState private var amountFocused: Bool

    private var amount: Decimal? { Money.parse(amountText) }
    private var canSave: Bool { amount != nil && !title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $isExpense) {
                        Text("Expense").tag(true)
                        Text("Income").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())

                    TextField("0.00", text: $amountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .focused($amountFocused)
                        .accessibilityLabel("Amount")
                }

                Section {
                    TextField(isExpense ? "What was it?" : "Where's it from?", text: $title)
                    if isExpense {
                        Picker("Category", selection: $category) {
                            Text("None").tag(BudgetCategory?.none)
                            ForEach(categories) { cat in
                                Label(cat.name, systemImage: cat.symbol).tag(Optional(cat))
                            }
                        }
                    }
                    DatePicker("Date", selection: $date, displayedComponents: [.date])
                }

                Section("Note") {
                    TextField("Optional", text: $note, axis: .vertical).lineLimit(1...4)
                }

                if entry != nil {
                    Section {
                        Button("Delete", role: .destructive) {
                            if let entry { context.delete(entry) }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(entry == nil ? "New entry" : "Edit entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let entry else {
            amountFocused = true
            return
        }
        amountText = NSDecimalNumber(decimal: entry.amount).stringValue
        isExpense = entry.isExpense
        title = entry.title
        date = entry.date
        note = entry.note
        category = entry.category
    }

    private func save() {
        guard let amount else { return }
        let target: LedgerEntry
        if let entry {
            target = entry
        } else {
            target = LedgerEntry(title: "", amount: 0, isExpense: true, date: date)
            context.insert(target)
        }
        target.title = title.trimmingCharacters(in: .whitespaces)
        target.amount = amount
        target.isExpense = isExpense
        target.date = date
        target.note = note
        target.category = isExpense ? category : nil
        dismiss()
    }
}
