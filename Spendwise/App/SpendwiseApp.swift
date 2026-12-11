import SwiftData
import SwiftUI

@main
struct SpendwiseApp: App {
    @State private var lock = AppLock()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(lock)
        }
        .modelContainer(for: [LedgerEntry.self, BudgetCategory.self])
    }
}

struct RootView: View {
    @Environment(AppLock.self) private var lock
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            OverviewView()
                .tabItem { Label("Overview", systemImage: "chart.pie.fill") }
            ActivityView()
                .tabItem { Label("Activity", systemImage: "list.bullet.rectangle.fill") }
            BudgetsView()
                .tabItem { Label("Budgets", systemImage: "gauge.with.dots.needle.50percent") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
        }
        // Hide everything (including the app switcher snapshot) while locked or inactive.
        .overlay {
            if lock.isLocked {
                LockScreen(lock: lock).transition(.opacity)
            } else if scenePhase != .active && lock.isEnabled {
                Rectangle().fill(.regularMaterial).ignoresSafeArea()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: lock.isLocked)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { lock.lockIfNeeded() }
        }
        .task { SampleData.ensureDefaultCategories(in: context) }
    }
}
