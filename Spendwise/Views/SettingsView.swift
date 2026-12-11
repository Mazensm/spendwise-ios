import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(AppLock.self) private var lock
    @Environment(\.modelContext) private var context
    @Query private var entries: [LedgerEntry]
    @AppStorage("currencyCode") private var currencyCode = Locale.current.currency?.identifier ?? "USD"
    @State private var confirmErase = false

    private let currencies = ["USD", "EUR", "GBP", "CAD", "SDG", "EGP", "AED", "SAR"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(
                        "Lock with \(lock.biometryName)",
                        isOn: Binding(
                            get: { lock.isEnabled },
                            set: { newValue in Task { await lock.setEnabled(newValue) } }
                        )
                    )
                    .disabled(!lock.canUseDeviceAuthentication)
                } header: {
                    Text("Privacy")
                } footer: {
                    Text(lock.canUseDeviceAuthentication
                         ? "Spendwise locks when you leave the app and hides your balances from the app switcher."
                         : "Set a device passcode to use app lock.")
                }

                Section("Display") {
                    Picker("Currency", selection: $currencyCode) {
                        ForEach(currencies, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section {
                    if let url = exportFile() {
                        ShareLink(item: url) {
                            Label("Export CSV", systemImage: "square.and.arrow.up")
                        }
                    }
                    Button {
                        SampleData.insertDemoTransactions(into: context)
                    } label: {
                        Label("Load demo data", systemImage: "wand.and.stars")
                    }
                    Button(role: .destructive) {
                        confirmErase = true
                    } label: {
                        Label("Erase all entries", systemImage: "trash")
                    }
                } header: {
                    Text("Data")
                } footer: {
                    Text("\(entries.count) entries, stored only on this device.")
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog("Erase all \(entries.count) entries? This can't be undone.", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Erase everything", role: .destructive) {
                    for entry in entries { context.delete(entry) }
                }
            }
        }
    }

    private func exportFile() -> URL? {
        guard !entries.isEmpty else { return nil }
        let rows = entries.map {
            CSVExporter.Row(date: $0.date, title: $0.title, category: $0.category?.name ?? "", amount: $0.amount, isExpense: $0.isExpense, note: $0.note)
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("spendwise-export.csv")
        do {
            try CSVExporter.csv(rows).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
