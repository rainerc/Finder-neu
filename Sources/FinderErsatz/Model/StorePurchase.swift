import AppKit
import Observation
import StoreKit

/// Testzeitraum und Kauf der App-Store-Version (rainerc/twinpanes-issues#37).
///
/// Die Store-Version ist kostenlos zu laden und wird per In-App-Kauf freigeschaltet. Den Testzeitraum startet ein
/// zweiter, kostenloser In-App-Kauf (Apples empfohlener Weg für Testphasen bei Einmalkäufen, Guideline 3.1.1).
/// Beginn des Tests = Kaufdatum dieser Transaktion (von Apple signiert, lässt sich über die Uhr nicht verschieben).
/// Nach `trialDays` Tagen zeigt die App statt der Fenster nur noch das Kauffenster (`isLocked`), bis gekauft ist.
/// Die direkte Version nutzt stattdessen `LicenseManager` (Paddle) und läuft nach dem Test weiter.
@MainActor
@Observable
final class StorePurchase {
    static let shared = StorePurchase()

    static let unlockID = "de.clodius.twinfold.store.unlock"
    static let trialID = "de.clodius.twinfold.store.trial"
    static let trialDays = 30
    /// Ab so vielen Resttagen erinnert die App beim Start an das Ende des Tests
    static let warnDays = 5

    enum Status: Equatable {
        case loading
        case notStarted
        case trial(ends: Date)
        case expired
        case purchased
    }

    private(set) var status: Status = .loading
    private(set) var unlockProduct: Product?
    private(set) var trialProduct: Product?
    /// Läuft gerade ein Kauf oder eine Wiederherstellung?
    private(set) var busy = false
    /// Fehlermeldung für das Kauffenster
    var message: String?

    private var started = false
    private var updates: Task<Void, Never>?
    private var timer: Timer?

    /// Gilt für diese Ausgabe überhaupt ein Kauf? Nur die Store-Version; die Demo-App für die Store-Bilder
    /// (`de.clodius.twinfold.demo`, scripts/store-screenshots.py) läuft ohne.
    static var applies: Bool {
        Distribution.isAppStore && !(Bundle.main.bundleIdentifier ?? "").hasSuffix(".demo")
    }

    /// Statt der Fenster nur das Kauffenster zeigen (vor dem Test, nach dem Test, solange noch geprüft wird)
    var isLocked: Bool {
        guard Self.applies else { return false }
        switch status {
        case .loading, .notStarted, .expired: return true
        case .trial, .purchased: return false
        }
    }

    var isPurchased: Bool { status == .purchased }

    /// Volle Tage, die vom Test noch übrig sind (aufgerundet, mindestens 1 solange er läuft)
    var trialDaysLeft: Int? {
        guard case .trial(let ends) = status else { return nil }
        return max(1, Int((ends.timeIntervalSinceNow / 86_400).rounded(.up)))
    }

    /// Einmal beim Start: Käufe lesen, auf neue Transaktionen hören, Produkte laden
    func start() {
        guard Self.applies, !started else { return }
        started = true
        #if DEBUG
        if let simulated = Self.simulatedStatus() {
            status = simulated
            return
        }
        #endif
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                await self?.refresh()
            }
        }
        Task {
            await refresh()
            await loadProducts()
        }
        // Ein laufender Test kann ablaufen, während die App offen ist
        timer = Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { _ in
            MainActor.assumeIsolated { StorePurchase.shared.recheckExpiry() }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { StorePurchase.shared.recheckExpiry() }
        }
    }

    /// Käufe neu lesen (bei StoreKit lokal zwischengespeichert, geht auch ohne Netz)
    func refresh() async {
        var purchased = false
        var trialStart: Date?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result, transaction.revocationDate == nil else { continue }
            switch transaction.productID {
            case Self.unlockID: purchased = true
            case Self.trialID: trialStart = transaction.originalPurchaseDate
            default: break
            }
        }
        if purchased {
            status = .purchased
        } else if let trialStart {
            let ends = trialStart.addingTimeInterval(TimeInterval(Self.trialDays) * 86_400)
            status = ends > .now ? .trial(ends: ends) : .expired
        } else {
            status = .notStarted
        }
    }

    private func recheckExpiry() {
        if case .trial(let ends) = status, ends <= .now { status = .expired }
    }

    func loadProducts() async {
        do {
            let products = try await Product.products(for: [Self.unlockID, Self.trialID])
            unlockProduct = products.first { $0.id == Self.unlockID }
            trialProduct = products.first { $0.id == Self.trialID }
        } catch {
            message = String(localized: "Der App Store ist gerade nicht erreichbar. Bitte versuch es später noch einmal.")
        }
    }

    func startTrial() async { await buy(Self.trialID) }

    func buyUnlock() async { await buy(Self.unlockID) }

    private func product(_ id: String) -> Product? { id == Self.unlockID ? unlockProduct : trialProduct }

    private func buy(_ id: String) async {
        message = nil
        if product(id) == nil { await loadProducts() }
        guard let product = product(id) else {
            message = message ?? String(localized: "Der App Store ist gerade nicht erreichbar. Bitte versuch es später noch einmal.")
            return
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                guard case .verified(let transaction) = result else {
                    message = String(localized: "Der Kauf konnte nicht bestätigt werden.")
                    return
                }
                await transaction.finish()
                await refresh()
            case .pending:
                message = String(localized: "Der Kauf wartet noch auf eine Bestätigung (zum Beispiel durch die Familienfreigabe).")
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = error.localizedDescription
        }
    }

    /// Käufe von einem anderen Mac oder nach einer Neuinstallation übernehmen
    func restore() async {
        message = nil
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            if status != .purchased {
                message = String(localized: "Für diese Apple-ID wurde kein Kauf von TwinPanes gefunden.")
            }
        } catch {
            message = error.localizedDescription
        }
    }

    /// Kurz vor Ende des Tests beim Start erinnern, höchstens einmal am Tag
    func remindIfNeeded() {
        guard let days = trialDaysLeft, days <= Self.warnDays else { return }
        let key = "store.lastTrialReminder"
        if let last = UserDefaults.standard.object(forKey: key) as? Date, Date.now.timeIntervalSince(last) < 20 * 3600 { return }
        UserDefaults.standard.set(Date.now, forKey: key)
        let alert = NSAlert()
        alert.messageText = days == 1
            ? String(localized: "Dein Testzeitraum endet morgen")
            : String(localized: "Dein Testzeitraum endet in \(days) Tagen")
        alert.informativeText = String(localized: "Danach startet TwinPanes nur noch mit dem Kauffenster. Mit einem einmaligen Kauf schaltest du die App dauerhaft frei; deine Einstellungen bleiben erhalten.")
        alert.addButton(withTitle: String(localized: "Jetzt kaufen …"))
        alert.addButton(withTitle: String(localized: "Später"))
        if alert.runModal() == .alertFirstButtonReturn {
            StorePurchaseWindowController.shared.show()
        }
    }

    #if DEBUG
    /// Zum Ansehen ohne App Store: Startparameter `-storeSimulate notStarted|trial|ending|expired|purchased`
    private static func simulatedStatus() -> Status? {
        switch UserDefaults.standard.string(forKey: "storeSimulate") {
        case "notStarted": return .notStarted
        case "trial": return .trial(ends: .now.addingTimeInterval(20 * 86_400))
        case "ending": return .trial(ends: .now.addingTimeInterval(3 * 86_400))
        case "expired": return .expired
        case "purchased": return .purchased
        default: return nil
        }
    }
    #endif
}
