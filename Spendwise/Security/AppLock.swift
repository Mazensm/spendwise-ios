import LocalAuthentication
import Observation
import SwiftUI

/// Locks the app behind Face ID / Touch ID / passcode when enabled, and re-locks whenever
/// the app goes to the background so balances never show in the app switcher.
@MainActor
@Observable
final class AppLock {
    var isLocked: Bool
    var lastError: String?

    private static let enabledKey = "appLockEnabled"

    var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Self.enabledKey) }
    }

    init() {
        let enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        isEnabled = enabled
        isLocked = enabled
    }

    var biometryName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    var canUseDeviceAuthentication: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func lockIfNeeded() {
        if isEnabled { isLocked = true }
    }

    func unlock() async {
        guard isEnabled else {
            isLocked = false
            return
        }
        let context = LAContext()
        context.localizedCancelTitle = "Not now"
        do {
            // .deviceOwnerAuthentication falls back to the device passcode if biometrics fail.
            let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock Spendwise")
            isLocked = !ok
            lastError = nil
        } catch {
            lastError = (error as? LAError)?.code == .userCancel ? nil : error.localizedDescription
        }
    }

    /// Turning the lock on requires authenticating first, so nobody can enable it on someone else's phone.
    func setEnabled(_ enabled: Bool) async {
        guard enabled else {
            isEnabled = false
            isLocked = false
            return
        }
        let context = LAContext()
        do {
            if try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Turn on app lock") {
                isEnabled = true
            }
        } catch {
            lastError = error.localizedDescription
        }
    }
}

struct LockScreen: View {
    let lock: AppLock

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: lock.biometryName == "Face ID" ? "faceid" : "lock.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("Spendwise is locked").font(.title2.bold())
            if let error = lock.lastError {
                Text(error).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            Button("Unlock with \(lock.biometryName)") {
                Task { await lock.unlock() }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        .task { await lock.unlock() }
    }
}
