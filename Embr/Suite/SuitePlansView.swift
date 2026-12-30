//
//  SuitePlansView.swift
//  Embr
//
//  The screen that sells the Miller Suite plans, reached from About & Support.
//  Every price comes from StoreKit.
//

import SwiftUI
import MillerSuite

struct SuitePlansView: View {
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyURL = URL(string: "https://wemiller.com/privacy/")!

    let store: SuiteStore

    private var model: SuitePaywallModel { store.plans }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Everything in Embr works without a plan. Nothing here is locked.")
                    .font(.headline)
                    .accessibilityIdentifier("suite.truth")
                Text("Suite unlocks the paid features in the Miller Suite apps. Ultimate unlocks every app and game, including Player Won.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                status
                if SuiteGate.offersPlans(to: store.standing) {
                    ForEach(model.plans) { plan in row(plan) }
                }
                if let message = model.message {
                    Text(LocalizedStringKey(message))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("suite.message")
                }
                extras
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Miller Suite")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { purchaseBar }
        .task { await store.load() }
    }

    @ViewBuilder private var status: some View {
        switch store.standing {
        case .free: EmptyView()
        case .suite: owned("Your Miller Suite membership is active. Thank you.")
        case .ultimate: owned("Your Ultimate membership is active. Thank you.")
        case .lifetime: owned("Ultimate Lifetime is yours. Thank you.")
        }
    }

    private func owned(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .accessibilityIdentifier("suite.owned")
    }

    private func row(_ plan: SuitePaywallModel.Plan) -> some View {
        let selected = model.selected == plan.id
        return Button {
            model.selected = plan.id
        } label: {
            HStack(spacing: 10) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(plan)).font(.body.weight(.semibold))
                    subtitle(plan).font(.caption).foregroundStyle(.secondary)
                    if let percent = model.savings(for: plan) {
                        Text("Save \(percent)%").font(.caption.weight(.bold)).foregroundStyle(.tint)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Text(verbatim: plan.displayPrice).font(.body.weight(.semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.clear), lineWidth: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("suite.plan.\(plan.tier?.rawValue ?? "own").\(periodName(plan.kind))")
    }

    private func periodName(_ kind: SuitePaywallModel.Kind) -> String {
        switch kind {
        case .monthly: "monthly"
        case .yearly: "yearly"
        case .lifetime: "lifetime"
        }
    }

    private func title(_ plan: SuitePaywallModel.Plan) -> LocalizedStringKey {
        let ultimate = plan.tier == .ultimate
        switch plan.kind {
        case .monthly: return ultimate ? "Ultimate Monthly" : "Suite Monthly"
        case .yearly: return ultimate ? "Ultimate Yearly" : "Suite Yearly"
        case .lifetime: return "Ultimate Lifetime"
        }
    }

    private func subtitle(_ plan: SuitePaywallModel.Plan) -> Text {
        switch plan.kind {
        case .monthly: return Text("Billed monthly")
        case .yearly:
            if let days = plan.trialDays { return Text("\(days)-day free trial, then yearly") }
            return Text("Billed yearly")
        case .lifetime: return Text("One payment, no subscription and nothing to cancel.")
        }
    }

    private var extras: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button("Restore purchases") { Task { await model.restore() } }
                .disabled(model.busy)
                .accessibilityIdentifier("suite.restore")
            // Apple's own sheet: how a gifted code is used.
            Button { Task { await SuiteOfferCode.present() } } label: { Label("Redeem offer code", systemImage: "gift") }
                .accessibilityIdentifier("suite.redeem")
            Text("Paid features are completely optional. This is one of more than 24 apps that one person makes as a hobby project, not as a full-time job. Your support funds new features and the fixes each new device and software update requires. If you find it useful, it is appreciated, and the free app stays free either way.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("suite.note")
        }
        .padding(.top, 6)
    }

    private var purchaseBar: some View {
        VStack(spacing: 8) {
            if SuiteGate.offersPlans(to: store.standing), let plan = model.selectedPlan {
                Button {
                    Task { await model.buySelected() }
                } label: {
                    buyTitle(plan)
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(model.busy)
                .accessibilityIdentifier("suite.buy")

                Group {
                    if plan.kind == .lifetime {
                        Text("One payment, no subscription and nothing to cancel.")
                    } else {
                        Text(verbatim: SuiteCopy.renewalLine(period: plan.kind == .yearly ? .year : .month,
                                                             trialDays: plan.trialDays, price: plan.displayPrice))
                    }
                    if SuiteGate.warnsAboutRunningSubscription(standing: store.standing, buyingLifetime: plan.kind == .lifetime) {
                        Text("A subscription you already have keeps renewing until you cancel it in your Apple Account settings.")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 18) {
                Link("Terms of Use", destination: Self.termsURL)
                Link("Privacy Policy", destination: Self.privacyURL)
            }
            .font(.caption)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private func buyTitle(_ plan: SuitePaywallModel.Plan) -> Text {
        if plan.kind == .lifetime { return Text("Buy for \(plan.displayPrice)") }
        if let days = plan.trialDays { return Text("Try \(days) days free") }
        return Text("Subscribe")
    }
}
