//
//  SettingIntents.swift
//  Embr
//
//  Get/Set intents over a dynamic setting-key entity. Embr's settings today
//  are the extra payment amount and its schedule. The catalog carries an
//  `isSecret` flag and GetSetting refuses to read secret-flagged settings —
//  Embr currently has no secrets, but the gate is structural so future
//  sensitive settings are never exposed to Shortcuts by accident.
//

import AppIntents
import Foundation

// MARK: - Setting catalog

struct SettingDescriptor {
    let key: String
    let title: String
    let isSecret: Bool
    let allowedValues: [String]?

    static let catalog: [SettingDescriptor] = [
        SettingDescriptor(
            key: "extra-payment-amount",
            title: "Extra Payment Amount",
            isSecret: false,
            allowedValues: nil
        ),
        SettingDescriptor(
            key: "extra-payment-schedule",
            title: "Extra Payment Schedule",
            isSecret: false,
            allowedValues: ExtraPaymentSchedule.allCases.map(\.rawValue)
        ),
        // SECRETS RULE: anything marked isSecret: true is settable but never
        // gettable through Shortcuts. (No secret settings exist yet.)
    ]

    static func descriptor(for key: String) -> SettingDescriptor? {
        catalog.first { $0.key == key }
    }
}

// MARK: - Entity

struct SettingEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = TypeDisplayRepresentation(name: "Embr Setting")
    static var defaultQuery = SettingEntityQuery()

    var id: String

    @Property(title: "Name")
    var title: String

    @Property(title: "Is Secret")
    var isSecret: Bool

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", image: .init(systemName: "gearshape"))
    }

    init(descriptor: SettingDescriptor) {
        self.id = descriptor.key
        self.title = descriptor.title
        self.isSecret = descriptor.isSecret
    }
}

struct SettingEntityQuery: EntityQuery, EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [SettingEntity] {
        identifiers.compactMap { SettingDescriptor.descriptor(for: $0).map(SettingEntity.init) }
    }

    func suggestedEntities() async throws -> [SettingEntity] {
        SettingDescriptor.catalog.map(SettingEntity.init)
    }

    func entities(matching string: String) async throws -> [SettingEntity] {
        SettingDescriptor.catalog
            .filter { $0.title.localizedCaseInsensitiveContains(string) }
            .map(SettingEntity.init)
    }
}

// MARK: - Errors

enum SettingIntentError: Error, CustomLocalizedStringResourceConvertible {
    case secretNotReadable
    case unknownSetting
    case invalidValue(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .secretNotReadable:
            return "That setting is private and can't be read from Shortcuts."
        case .unknownSetting:
            return "That setting doesn't exist."
        case .invalidValue(let detail):
            return "That value isn't valid: \(detail)"
        }
    }
}

// MARK: - Get

struct GetSettingIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static var title: LocalizedStringResource = "Get Embr Setting"
    static var description = IntentDescription(
        "Reads one of Embr's settings, like the extra payment amount.",
        categoryName: "Settings"
    )

    @Parameter(title: "Setting")
    var setting: SettingEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$setting)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        // SECRETS GATE: secret-flagged settings are never readable.
        guard !setting.isSecret else { throw SettingIntentError.secretNotReadable }

        let tracker = AppIntentsEnvironment.tracker()
        let value: String
        switch setting.id {
        case "extra-payment-amount":
            value = String(format: "%.2f", tracker.getExtraPayment())
        case "extra-payment-schedule":
            value = tracker.extraPaymentSchedule.rawValue
        default:
            throw SettingIntentError.unknownSetting
        }
        return .result(value: value, dialog: "\(setting.title) is \(value).")
    }
}

// MARK: - Set

struct SetSettingIntent: AppIntent {
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
    static var title: LocalizedStringResource = "Set Embr Setting"
    static var description = IntentDescription(
        "Updates one of Embr's settings, like the extra payment amount.",
        categoryName: "Settings"
    )

    @Parameter(title: "Setting")
    var setting: SettingEntity

    @Parameter(title: "Value", description: "The new value. For the schedule use Monthly, Bi-weekly, Quarterly, or Annually.")
    var value: String

    static var parameterSummary: some ParameterSummary {
        Summary("Set \(\.$setting) to \(\.$value)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let tracker = AppIntentsEnvironment.tracker()
        switch setting.id {
        case "extra-payment-amount":
            guard let amount = Double(value.filter("0123456789.".contains)), amount >= 0, amount.isFinite else {
                throw SettingIntentError.invalidValue("enter a non-negative number.")
            }
            await MainActor.run { tracker.updateExtraPayment(amount) }
            return .result(value: String(format: "%.2f", amount), dialog: "Extra payment set to \(String(format: "%.2f", amount)).")

        case "extra-payment-schedule":
            guard let schedule = ExtraPaymentSchedule.allCases.first(where: { $0.rawValue.localizedCaseInsensitiveCompare(value) == .orderedSame }) else {
                throw SettingIntentError.invalidValue("use Monthly, Bi-weekly, Quarterly, or Annually.")
            }
            await MainActor.run { tracker.updateExtraPaymentSchedule(schedule) }
            return .result(value: schedule.rawValue, dialog: "Extra payment schedule set to \(schedule.rawValue).")

        default:
            throw SettingIntentError.unknownSetting
        }
    }
}
