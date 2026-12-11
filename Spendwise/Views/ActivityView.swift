import SwiftData
import SwiftUI

struct ActivityView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \LedgerEntry.date, order: .reverse) private var entries: [LedgerEntry]
    @State private var search = ""
    @State private var editing: LedgerEntry?
    @State private var creating = false

    private var filtered: [LedgerEntry] {
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return entries }
        return entries.filter {
            $0.title.localizedCaseInsensitiveContains(q)
                || ($0.category?.name.localizedCaseInsensitiveContains(q) ?? false)
                || $0.note.localizedCaseInsensitiveContains(q)
        }
    }

    private struct DayGroup: Identifiable {
        let day: Date
        let items: [LedgerEntry]
        var id: Date { day }
    }

    private var days: [DayGroup] {
        let grouped = Dictionary(grouping: filtered) { Calendar.current.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { DayGroup(day: $0, items: grouped[$0] ?? []) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(days) { group in
                    Section {
                        ForEach(group.items) { entry in
                            Button { editing = entry } label: { EntryRow(entry: entry) }
                                .buttonStyle(.plain)
                        }
                        .onDelete { offsets in
                            for index in offsets { context.delete(group.items[index]) }
                        }
                    } header: {
                        HStack {
                            Text(group.day, format: .dateTime.weekday(.wide).month().day())
                            Spacer()
                            let spent = group.items.filter(\.isExpense).reduce(Decimal(0)) { $0 + $1.amount }
                            if spent > 0 { Text(Money.format(-spent)).monospacedDigit() }
                        }
                    }
                }
            }
            .overlay {
                if entries.isEmpty {
                    ContentUnavailableView {
                        Label("Nothing logged yet", systemImage: "tray")
                    } description: {
                        Text("Tap + to add your first expense or paycheck.")
                    }
                } else if filtered.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
            .searchable(text: $search, prompt: "Search title, category or note")
            .navigationTitle("Activity")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { creating = true } label: { Label("Add", systemImage: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $creating) { EntryEditor(entry: nil) }
            .sheet(item: $editing) { EntryEditor(entry: $0) }
        }
    }
}

struct EntryRow: View {
    let entry: LedgerEntry

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: entry.category?.symbol ?? (entry.isExpense ? "creditcard.fill" : "arrow.down.circle.fill"))
                .font(.subheadline)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color(hex: entry.category?.colorHex ?? "#64748b").gradient, in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.body)
                Text(entry.category?.name ?? (entry.isExpense ? "Uncategorized" : "Income"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(Money.format(entry.isExpense ? -entry.amount : entry.amount, signed: !entry.isExpense))
                .font(.body.monospacedDigit().weight(.semibold))
                .foregroundStyle(entry.isExpense ? Color.primary : Color.green)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ActivityView().modelContainer(SampleData.previewContainer)
}
