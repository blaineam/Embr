//
//  EmbrArt.swift
//  Embr
//
//  The artwork of the plans screen: the cards from Embr's icon floating apart,
//  and one live little scene for each feature. Everything fits the frame it is
//  given, follows light and dark, shows amounts in the reader's own currency,
//  and holds still for people who prefer less motion (SuiteMotion sees to that).
//
//  docs/plans-art/cards.html draws the four cards (Assets.xcassets/PlusCard1-4).
//

import MillerSuite
import SwiftUI

enum EmbrPalette {
    static let red = Color(red: 0.92, green: 0.19, blue: 0.13)
    static let orange = Color(red: 0.98, green: 0.42, blue: 0.17)
    static let pink = Color(red: 0.94, green: 0.28, blue: 0.49)
    static let violet = Color(red: 0.56, green: 0.36, blue: 0.95)
    static let sky = Color(red: 0.25, green: 0.63, blue: 0.96)

    static let confetti = [red, orange, pink, violet, sky]
}

/// The opening scene: Embr's four cards, drifting apart in a warm glow.
struct EmbrHero: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            // The stack is 1.33 card widths tall. The screen's headline covers
            // the lowest fifth of this scene, so the stack sits a little high.
            let card = min(size.width * 0.68, size.height * 0.60)
            ZStack {
                glow(in: size)
                rings(in: size)
                SuiteConfetti(colors: EmbrPalette.confetti, count: 46)
                SuiteMotion { time in
                    ZStack {
                        ForEach(0..<4, id: \.self) { index in
                            let level = CGFloat(3 - index)
                            Image("PlusCard\(4 - index)")
                                .resizable()
                                .scaledToFit()
                                .frame(width: card)
                                .shadow(color: .black.opacity(scheme == .dark ? 0.5 : 0.2), radius: card * 0.05, y: card * 0.05)
                                .offset(y: (level - 1.5) * card * 0.15 - size.height * 0.02 + sin(time * 0.9 + Double(level) * 0.7) * card * 0.012)
                        }
                    }
                }
                .frame(width: size.width, height: size.height)
            }
            .frame(width: size.width, height: size.height)
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private func glow(in size: CGSize) -> some View {
        RadialGradient(colors: [EmbrPalette.red.opacity(scheme == .dark ? 0.62 : 0.34), .clear],
                       center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: max(size.width, size.height) * 0.62)
    }

    private func rings(in size: CGSize) -> some View {
        ZStack {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .stroke(EmbrPalette.red.opacity(0.28 - Double(index) * 0.08), lineWidth: 1)
                    .frame(width: size.width * (0.78 + CGFloat(index) * 0.24))
            }
        }
    }
}

/// "All of them in one place": debts of every kind, each on its way down.
struct DebtsScene: View {
    @Environment(\.colorScheme) private var scheme

    private struct Sample {
        let name: LocalizedStringKey
        let owed: Double
        let paid: CGFloat
        let day: Int
        let color: Color
    }

    private let samples = [
        Sample(name: "Home repair", owed: 1_180, paid: 0.82, day: 8, color: EmbrPalette.violet),
        Sample(name: "Student loan", owed: 9_640, paid: 0.38, day: 1, color: EmbrPalette.pink),
        Sample(name: "Car loan", owed: 12_300, paid: 0.55, day: 20, color: EmbrPalette.orange),
        Sample(name: "Rewards card", owed: 3_250, paid: 0.68, day: 15, color: EmbrPalette.red),
    ]

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height
            ZStack {
                LinearGradient(colors: scheme == .dark ? [EmbrPalette.red, EmbrPalette.pink.opacity(0.75)]
                                                       : [EmbrPalette.red.opacity(0.42), EmbrPalette.violet.opacity(0.36)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(spacing: height * 0.02) {
                    ForEach(samples.indices, id: \.self) { index in
                        row(samples[index], height: height * 0.205)
                            .frame(width: proxy.size.width * (0.70 + CGFloat(index) * 0.055))
                    }
                }
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private func row(_ sample: Sample, height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: height * 0.12) {
            HStack(spacing: height * 0.16) {
                RoundedRectangle(cornerRadius: height * 0.07, style: .continuous)
                    .fill(sample.color.gradient)
                    .frame(width: height * 0.46, height: height * 0.32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(sample.name).font(.system(size: height * 0.22, weight: .semibold))
                    Text("Due Day: \(sample.day)").font(.system(size: height * 0.16)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Text(verbatim: SampleMoney.text(sample.owed)).font(.system(size: height * 0.23, weight: .semibold))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.12))
                GeometryReader { bar in Capsule().fill(sample.color).frame(width: bar.size.width * sample.paid) }
            }
            .frame(height: max(3, height * 0.07))
        }
        .padding(.horizontal, height * 0.2)
        .frame(height: height)
        .background(scheme == .dark ? Color(red: 0.15, green: 0.06, blue: 0.07) : .white,
                    in: RoundedRectangle(cornerRadius: height * 0.2, style: .continuous))
        .shadow(color: .black.opacity(0.14), radius: height * 0.12, y: height * 0.06)
    }
}

/// "Payments that log themselves": a month with its due dates ticked off.
struct ScheduleScene: View {
    @Environment(\.colorScheme) private var scheme

    private let ticked: [Int: Color] = [1: EmbrPalette.pink, 15: EmbrPalette.red, 20: EmbrPalette.orange]
    /// The sample month starts on the third column.
    private let lead = 2

    var body: some View {
        GeometryReader { proxy in
            let cell = min(proxy.size.width * 0.80 / 7.6, proxy.size.height * 0.78 / 5.8)
            ZStack {
                LinearGradient(colors: [EmbrPalette.violet.opacity(scheme == .dark ? 0.55 : 0.30), EmbrPalette.pink.opacity(scheme == .dark ? 0.6 : 0.32)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                VStack(spacing: 0) {
                    ForEach(0..<5, id: \.self) { week in
                        HStack(spacing: 0) {
                            ForEach(0..<7, id: \.self) { column in
                                day(week * 7 + column - lead + 1, cell: cell)
                            }
                        }
                    }
                }
                .padding(cell * 0.3)
                .background(scheme == .dark ? Color(red: 0.15, green: 0.06, blue: 0.07) : .white,
                            in: RoundedRectangle(cornerRadius: cell * 0.6, style: .continuous))
                .shadow(color: .black.opacity(0.16), radius: cell * 0.4, y: cell * 0.2)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private func day(_ number: Int, cell: CGFloat) -> some View {
        ZStack {
            if let color = ticked[number] {
                Circle().fill(color).padding(cell * 0.06)
                Image(systemName: "checkmark").font(.system(size: cell * 0.42, weight: .bold)).foregroundStyle(.white)
            } else if (1...31).contains(number) {
                Text(verbatim: number.formatted()).font(.system(size: cell * 0.44)).foregroundStyle(.secondary)
            }
        }
        .frame(width: cell, height: cell)
    }
}

/// "A finish worth cheering": the number everyone here is working toward.
struct PayoffScene: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                LinearGradient(colors: scheme == .dark ? [EmbrPalette.orange.opacity(0.75), EmbrPalette.pink.opacity(0.75)]
                                                       : [EmbrPalette.orange.opacity(0.28), EmbrPalette.pink.opacity(0.40)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                SuiteConfetti(colors: EmbrPalette.confetti, count: 30, seed: 7)
                VStack(spacing: 0) {
                    Text(verbatim: SampleMoney.text(0))
                        .font(.system(size: side * 0.42, weight: .heavy, design: .rounded))
                    Text("Paid off").font(.system(size: side * 0.11, weight: .bold))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(scheme == .dark ? Color.white : Color(red: 0.70, green: 0.05, blue: 0.09))
                .padding(.horizontal, side * 0.06)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Sample amounts in the reader's currency, at a size that is ordinary there.
enum SampleMoney {
    static func text(_ dollars: Double, locale: Locale = .current) -> String {
        let code = locale.currency?.identifier ?? "USD"
        let scale = (FreePlan.totalLimit(currencyCode: code) ?? 30_000) / 30_000
        // Above dollar size, two leading figures are enough: ¥1,900,000, not ¥1,968,000.
        let amount = scale > 10 ? rounded(dollars * scale) : dollars
        return amount.formatted(.currency(code: code).precision(.fractionLength(0)).locale(locale))
    }

    private static func rounded(_ value: Double) -> Double {
        guard value > 0 else { return 0 }
        let step = pow(10, floor(log10(value)) - 1)
        return (value / step).rounded() * step
    }
}

/// The apps in a bundle, as a wall of their icons. Pictures are in
/// Assets.xcassets/SuiteIcons, named by bundle id; the wall draws each once.
enum BundleIcons {
    static let utilities = [
        "com.blainemiller.Luma", "com.blaineam.kith", "com.wemiller.blade", "com.blainemiller.Sami", "com.blainemiller.ReSpace",
        "com.blainemiller.Tom", "com.blainemiller.Blip", "com.blainemiller.SightQuick", "com.blainemiller.OwlPano",
        "com.cenode.TechyOwlFlyer", "com.blaineam.Mi-Speaks", "com.wemiller.keystone", "com.blainemiller.Deepsi",
        "com.blaineam.revela", "com.blainemiller.snapeye", "com.blainemiller.Monkr",
    ]
    static let games = [
        "com.blainemiller.parlor", "com.blainemiller.zap", "com.wemiller.afterglow", "com.blainemiller.pinline",
        "com.cenode.Tri-Add", "com.blainemiller.Tilebreak", "com.blainemiller.ridgeshot", "com.blainemiller.Kern",
    ]
    static let own = SuiteMembership.bundleID

    /// Games and utilities in turn, so a small picture shows both.
    static var everything: [String] {
        (0..<max(games.count, utilities.count)).flatMap { index in
            [games, utilities].compactMap { $0.indices.contains(index) ? $0[index] : nil }
        }
    }

    static func imageName(_ id: String) -> String { "Icon.\(id)" }

    @MainActor static func wall(_ ids: [String], colors: [Color]) -> SuiteIconWall {
        func icon(_ id: String) -> SuiteAppIcon { SuiteAppIcon(id: id, image: Image(imageName(id))) }
        return SuiteIconWall(own: icon(own), others: ids.map(icon), colors: colors)
    }
}

#Preview("Opening scene") { EmbrHero().frame(height: 380) }
#Preview("Features") {
    VStack(spacing: 12) {
        DebtsScene().frame(height: 260)
        HStack(spacing: 12) { ScheduleScene(); PayoffScene() }.frame(height: 180)
    }
    .padding()
}
