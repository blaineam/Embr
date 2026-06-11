//
//  AppShortcutsRegistrar.swift
//  Embr
//
//  Pushes the App Shortcuts registration to the system at the right time.
//
//  `EmbrAppShortcuts.updateAppShortcutParameters()` used to be called
//  synchronously from `EmbrApp.init()`. On the FIRST launch after an
//  install or update that call races linkd's indexing of the freshly
//  installed bundle and fails in-process with:
//
//      LNMetadataProviderErrorDomain Code=9004
//      "No app shortcuts provider mangled type name in bundle: com.blaineam.Embr"
//
//  (captured via `log stream --predicate 'subsystem CONTAINS "appintents"'`
//  in the iOS 26.4 simulator: the app's call fails ~7 ms after launch while
//  linkd finishes indexing ~1 s later). The API returns Void and only logs
//  the failure, so a single fire-and-forget call silently does nothing on
//  exactly the launch that matters — the first one after a TestFlight
//  install — leaving Siri's voice phrase set unregistered ("Embr hasn't
//  added support for Siri") while the Shortcuts app, which reads the static
//  bundle metadata directly, keeps working.
//
//  The registrar instead schedules a short burst of idempotent retries that
//  straddles the indexing window, and is re-armed every time the app comes
//  to the foreground (iOS is known to drop/expire the voice registration
//  for rarely used apps — see FB16978432).
//

import AppIntents
import Foundation

enum AppShortcutsRegistrar {

    /// Retry schedule (delays between attempts). The first attempt is
    /// immediate; the later ones clear linkd's post-install indexing window
    /// observed at ~1 s on device-class hardware.
    static let defaultDelays: [Duration] = [.zero, .seconds(2), .seconds(8)]

    private static var refreshTask: Task<Void, Never>?

    /// Schedules a registration burst. Safe to call repeatedly; a new call
    /// supersedes any burst still in flight.
    ///
    /// - Parameters:
    ///   - delays: Wait before each attempt (injectable for tests).
    ///   - perform: The registration action (injectable for tests).
    @MainActor
    static func refresh(
        delays: [Duration] = defaultDelays,
        perform: @escaping @MainActor () -> Void = {
            EmbrAppShortcuts.updateAppShortcutParameters()
        }
    ) {
        refreshTask?.cancel()
        refreshTask = Task { @MainActor in
            for delay in delays {
                if delay > .zero {
                    try? await Task.sleep(for: delay)
                }
                guard !Task.isCancelled else { return }
                perform()
            }
        }
    }

    /// Cancels any in-flight burst (test hook).
    @MainActor
    static func cancel() {
        refreshTask?.cancel()
        refreshTask = nil
    }
}
