//
//  DeepLink.swift
//  Embr
//
//  The embr:// deep-link vocabulary shared by the app (URL handling) and the
//  widget extensions (URL construction), so both sides can never drift apart.
//  Pure Foundation — hermetically unit-tested from EmbrTests.
//

import Foundation

/// A typed embr:// deep link.
///
/// - `embr://summary`        → bring the dashboard forward
/// - `embr://debt/<uuid>`    → open that debt's detail sheet
public enum DeepLink: Equatable {
    case summary
    case debt(UUID)

    public static let scheme = "embr"

    /// The canonical URL for this link (what widgets put in `Link` /
    /// `widgetURL`).
    public var url: URL {
        switch self {
        case .summary:
            return URL(string: "\(Self.scheme)://summary")!
        case .debt(let id):
            return URL(string: "\(Self.scheme)://debt/\(id.uuidString)")!
        }
    }

    /// Parse an incoming URL. Scheme and host match case-insensitively;
    /// anything that isn't a well-formed embr:// link is nil.
    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme else { return nil }
        switch url.host?.lowercased() {
        case "summary":
            self = .summary
        case "debt":
            guard let idString = url.pathComponents.dropFirst().first,
                  let id = UUID(uuidString: idString) else { return nil }
            self = .debt(id)
        default:
            return nil
        }
    }
}

/// Holds a debt deep link that arrived before its debt was loaded.
///
/// When a widget tap cold-launches the app, `onOpenURL` can fire before the
/// debt list has synced down from iCloud KVS (fresh installs, first launch on
/// a new device). Instead of silently dropping the route, the app queues the
/// debt id here and drains it whenever the debt list changes.
public struct PendingDeepLinkQueue: Equatable {

    /// The debt route waiting for its debt to appear, if any.
    public private(set) var pendingDebtID: UUID?

    public init() {}

    /// Process an incoming link against the currently loaded debts.
    /// Returns the debt id to present right now; queues it for later when
    /// the debt isn't loaded yet. `.summary` clears any queued route (the
    /// newest navigation intent always wins).
    public mutating func handle(_ link: DeepLink, isLoaded: (UUID) -> Bool) -> UUID? {
        switch link {
        case .summary:
            pendingDebtID = nil
            return nil
        case .debt(let id):
            if isLoaded(id) {
                pendingDebtID = nil
                return id
            }
            pendingDebtID = id
            return nil
        }
    }

    /// Call whenever the debt list changes. Returns the queued debt id once
    /// it becomes resolvable (clearing the queue); keeps waiting otherwise.
    public mutating func debtsDidChange(isLoaded: (UUID) -> Bool) -> UUID? {
        guard let id = pendingDebtID, isLoaded(id) else { return nil }
        pendingDebtID = nil
        return id
    }
}
