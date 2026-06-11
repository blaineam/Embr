//
//  EmbrTheme.swift
//  Embr
//
//  The "Ember Glow" brand palette shared by the iOS and watchOS widget
//  extensions. Mirrors the App Store screenshot gradient in
//  docs/appstore-screenshots/Embr-watch.monkr: a deep charcoal-brown base
//  (#160b06 → #2d130a → #491c0c) with a warm ember radial glow (#FF7A28)
//  and a faint red accent (#FF3B30).
//
//  Pure SwiftUI styling with static gradients only — no timers, no images —
//  so widget timeline snapshot rendering stays cheap. Excluded from the
//  coverage gate like the rest of the view-body code.
//

import SwiftUI
import WidgetKit

public enum EmbrTheme {

    // MARK: Brand colors

    /// Primary ember orange (#FF7A28).
    public static let ember = Color(red: 255 / 255, green: 122 / 255, blue: 40 / 255)
    /// Warm amber highlight (#FFBF69).
    public static let amber = Color(red: 255 / 255, green: 191 / 255, blue: 105 / 255)
    /// Flame-red accent (#FF3B30) — matches the app's red tint.
    public static let emberRed = Color(red: 255 / 255, green: 59 / 255, blue: 48 / 255)

    // Ember Glow dark base (#160b06 → #2d130a → #491c0c)
    static let charcoalTop = Color(red: 0x16 / 255, green: 0x0B / 255, blue: 0x06 / 255)
    static let charcoalMid = Color(red: 0x2D / 255, green: 0x13 / 255, blue: 0x0A / 255)
    static let charcoalDeep = Color(red: 0x49 / 255, green: 0x1C / 255, blue: 0x0C / 255)

    // Light-appearance warm base (cream → soft peach)
    static let creamTop = Color(red: 1.0, green: 0.97, blue: 0.93)
    static let creamBottom = Color(red: 1.0, green: 0.90, blue: 0.81)

    // MARK: Brand gradients

    /// Ember → amber stroke for progress bars and accent text.
    public static var emberGradient: LinearGradient {
        LinearGradient(colors: [ember, amber], startPoint: .leading, endPoint: .trailing)
    }

    /// Ember → amber tint for circular/linear gauges.
    public static var emberGaugeGradient: Gradient {
        Gradient(colors: [ember, amber])
    }
}

/// The Ember Glow `containerBackground` for Embr widgets.
///
/// System (home screen) families get the brand gradient — charcoal-to-ember
/// in dark mode, a warm cream glow in light mode. The watch Smart Stack
/// rectangular gets the dark brand gradient too. Circular/corner accessories
/// keep the standard `AccessoryWidgetBackground` and inline stays clear, so
/// lock screen and watch-face rendering remain monochrome-safe.
public struct EmberGlowBackground: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        switch family {
        case .accessoryRectangular:
            darkGlow
        case .accessoryInline:
            Color.clear
        case .accessoryCircular:
            AccessoryWidgetBackground()
        default:
            #if os(watchOS)
            AccessoryWidgetBackground() // .accessoryCorner
            #else
            if colorScheme == .light { lightGlow } else { darkGlow }
            #endif
        }
    }

    private var darkGlow: some View {
        ZStack {
            LinearGradient(
                colors: [EmbrTheme.charcoalTop, EmbrTheme.charcoalMid, EmbrTheme.charcoalDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [EmbrTheme.ember.opacity(0.38), .clear],
                center: UnitPoint(x: 0.5, y: 0.88),
                startRadius: 0,
                endRadius: 200
            )
            RadialGradient(
                colors: [EmbrTheme.emberRed.opacity(0.16), .clear],
                center: UnitPoint(x: 0.22, y: 0.18),
                startRadius: 0,
                endRadius: 150
            )
        }
    }

    private var lightGlow: some View {
        ZStack {
            LinearGradient(
                colors: [EmbrTheme.creamTop, EmbrTheme.creamBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [EmbrTheme.ember.opacity(0.20), .clear],
                center: UnitPoint(x: 0.5, y: 0.88),
                startRadius: 0,
                endRadius: 200
            )
        }
    }
}
