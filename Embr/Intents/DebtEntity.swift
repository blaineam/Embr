//
//  DebtEntity.swift
//  Embr
//
//  App Intents entity for a debt, with Spotlight indexing (IndexedEntity) so
//  searches like "car loan" surface the actual debt on device.
//

import AppIntents
import CoreSpotlight
import Foundation

struct DebtEntity: AppEntity, IndexedEntity {

    static var typeDisplayRepresentation: TypeDisplayRepresentation = TypeDisplayRepresentation(name: "Debt")
    static var defaultQuery = DebtEntityQuery()

    var id: UUID

    @Property(title: "Name")
    var name: String

    @Property(title: "Balance")
    var balance: Double

    @Property(title: "Starting Balance")
    var startingBalance: Double

    @Property(title: "Interest Rate")
    var interestRate: Double

    @Property(title: "Monthly Payment")
    var monthlyPayment: Double

    @Property(title: "Due Day of Month")
    var dueDay: Int

    var displayRepresentation: DisplayRepresentation {
        let currency = Locale.current.currencySymbol ?? "$"
        return DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(currency)\(String(format: "%.2f", balance)) remaining",
            image: .init(systemName: "creditcard.fill")
        )
    }

    init(debt: Debt) {
        self.id = debt.id
        self.name = debt.name
        self.balance = debt.balance
        self.startingBalance = debt.startingBalance
        self.interestRate = debt.interestRate
        self.monthlyPayment = debt.monthlyPayment
        self.dueDay = debt.dueDate
    }

    // MARK: - IndexedEntity

    var attributeSet: CSSearchableItemAttributeSet {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = name
        attributes.contentDescription = String(localized: "Debt in Embr — \(Locale.current.currencySymbol ?? "$")\(String(format: "%.2f", balance)) remaining")
        attributes.keywords = ["debt", "loan", "payoff", name]
        return attributes
    }
}

struct DebtEntityQuery: EntityQuery, EntityStringQuery {

    func entities(for identifiers: [UUID]) async throws -> [DebtEntity] {
        let tracker = AppIntentsEnvironment.tracker()
        return identifiers.compactMap { id in
            tracker.getDebt(id).map(DebtEntity.init)
        }
    }

    func suggestedEntities() async throws -> [DebtEntity] {
        let tracker = AppIntentsEnvironment.tracker()
        // Active debts first; paid-off debts aren't useful suggestions.
        return tracker.getDebts()
            .filter { $0.balance > 0.01 }
            .map(DebtEntity.init)
    }

    func entities(matching string: String) async throws -> [DebtEntity] {
        let tracker = AppIntentsEnvironment.tracker()
        return tracker.getDebts()
            .filter { $0.name.localizedCaseInsensitiveContains(string) }
            .map(DebtEntity.init)
    }
}

// MARK: - Spotlight donation

enum DebtSpotlightIndexer {

    /// (Re)donate all debts to Spotlight. Called at launch and whenever the
    /// debt list changes.
    static func reindex(_ debts: [Debt]) {
        guard !ProcessInfo.processInfo.arguments.contains("--uitesting") else { return }
        Task.detached(priority: .utility) {
            do {
                try await CSSearchableIndex.default().deleteAppEntities(ofType: DebtEntity.self)
                let entities = debts.map(DebtEntity.init)
                if !entities.isEmpty {
                    try await CSSearchableIndex.default().indexAppEntities(entities)
                }
            } catch {
                #if DEBUG
                print("[DebtSpotlightIndexer] Failed to index debts: \(error)")
                #endif
            }
        }
    }
}
