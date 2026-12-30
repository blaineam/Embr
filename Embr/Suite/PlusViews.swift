//
//  PlusViews.swift
//  Embr
//
//  The few places in the app that mention Embr Plus. Each one sits where the
//  feature is, says what stays free, and opens the plans on a tap.
//

import MillerSuite
import SwiftUI

/// Marks a feature that comes with Embr Plus.
private struct PlusBadge: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View { SuitePlusBadge(theme: scheme == .dark ? EmbrPaywall.dark : EmbrPaywall.light) }
}

/// The last row of the debt list on a full free plan.
struct AddMoreDebtsCard: View {
    let reason: FreePlan.Reason
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.headline)
                    .foregroundStyle(.tint)
                    .frame(width: 40, height: 40)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Add another debt").font(.headline).foregroundStyle(.primary)
                        PlusBadge()
                    }
                    explanation
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.accentColor.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("dashboard.addMore")
    }

    private var explanation: Text {
        switch reason {
        case .debtCount: Text("The free plan tracks two at a time. Paying one off makes room for the next.")
        case .totalOwed: Text("Everything here stays and keeps working. Embr Plus adds more.")
        }
    }
}

/// The plans sheet, and the quiet payoff note that can lead to it. Used once
/// on the dashboard and once on a debt's detail.
struct PlusPresentations: ViewModifier {
    @Binding var moment: PlusMoment?
    @ObservedObject var debtTracker: DebtTracker
    /// False while another screen in front shows the note.
    var showsNote = true

    func body(content: Content) -> some View {
        content
            .sheet(item: $moment) { moment in
                EmbrPlansSheet(moment: moment, debtTracker: debtTracker)
                    .onAppear { PlansOffer.center.plansOpened() }
            }
            .overlay(alignment: .bottom) {
                if showsNote, let note = debtTracker.payoffNote {
                    PayoffNoteView(note: note, seeCelebration: { moment = .celebration }, close: { debtTracker.payoffNote = nil })
                }
            }
    }
}

/// The payoff without Embr Plus: a quiet, honest well done.
struct PayoffNoteView: View {
    let note: PayoffNote
    let seeCelebration: () -> Void
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Group {
                    if note.isDebtFree { Text("You're debt free.") } else { Text("\(note.debtName) is paid off.") }
                }
                .font(.headline)
                .accessibilityIdentifier("payoff.title")
                Text("That took real work. Well done.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Celebrate it with Embr Plus", action: seeCelebration)
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("payoff.celebrate")
            }
            Spacer(minLength: 0)
            Button(action: close) {
                Image(systemName: "xmark").font(.footnote.weight(.bold)).foregroundStyle(.secondary)
                    .frame(width: 30, height: 30).contentShape(Rectangle())
            }
            .accessibilityLabel("Close")
            .accessibilityIdentifier("payoff.close")
        }
        .buttonStyle(.borderless)
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        .frame(maxWidth: 560)
        .padding()
    }
}

/// The debt form's scheduled payments. Turning it on needs Embr Plus; turning
/// it off never does.
struct AutoApplySection: View {
    @Binding var isOn: Bool
    let access: PlusAccess
    let openPlans: () -> Void

    var body: some View {
        Section {
            Toggle(isOn: Binding(get: { isOn }, set: { wanted in
                if wanted, !access.isOpen { openPlans() } else { isOn = wanted }
            })) {
                HStack(spacing: 8) {
                    Text("Auto-apply Payments")
                    if !access.isOpen { PlusBadge() }
                }
            }
            .accessibilityIdentifier("form.autoApply")
            Group {
                if isOn, !access.isOpen {
                    AutoApplyPausedNote(openPlans: openPlans)
                } else {
                    Text("When a due date passes, Embr applies that payment to the balance for you, including any months you missed. Update the balance any time to correct it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// A debt whose schedule is waiting because Embr Plus isn't active.
struct AutoApplyPausedNote: View {
    let openPlans: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Scheduled payments are paused. The balance stays as it is, and you can update it any time.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("autoApply.paused")
            Button("Resume with Embr Plus", action: openPlans)
                .font(.footnote.weight(.semibold))
                .buttonStyle(.borderless)
                .accessibilityIdentifier("autoApply.resume")
        }
    }
}

/// About & Support: which plan this is, and the way to the others.
struct PlanSection: View {
    @ObservedObject var debtTracker: DebtTracker
    @State private var showPlans = false
    private var source: PlusSource? { SuiteStore.shared.source }

    var body: some View {
        Section {
            if debtTracker.access.isOpen {
                if let status { Label(status, systemImage: "checkmark.seal.fill").accessibilityIdentifier("about.plan") }
            } else {
                Text(freeStatus).accessibilityIdentifier("about.plan")
            }
            if EmbrPlus.offersAnything(to: source) {
                Button { showPlans = true } label: { Label("See Plans", systemImage: "flame.fill") }
                    .accessibilityIdentifier("about.seePlans")
                    .sheet(isPresented: $showPlans) { EmbrPlansSheet(moment: .browse, debtTracker: debtTracker) }
            }
            if managesSubscription {
                Link("Manage Subscriptions", destination: EmbrPlus.manageSubscriptionsURL)
                    .accessibilityIdentifier("about.manageSubscriptions")
            }
        } header: {
            Text("Your plan")
        }
    }

    private var managesSubscription: Bool {
        switch source {
        case .subscription, .suite(.suite), .suite(.ultimate): true
        default: false
        }
    }

    private var status: LocalizedStringKey? {
        switch source {
        case .earlierBuyer: "You bought Embr early, so all of it is yours for good. Thank you."
        case .subscription: "Embr Plus is active. Thank you."
        case .lifetime: "Embr Plus Lifetime is yours. Thank you."
        case .suite(.lifetime): "Ultimate Lifetime is yours. Thank you."
        case .suite(.ultimate): "Your Ultimate membership is active. Thank you."
        case .suite: "Your Miller Suite membership is active. Thank you."
        case nil: nil
        }
    }

    private var freeStatus: String {
        if let limit = FreePlan.totalLimitText() {
            return String(localized: "Free plan: two debts at a time, less than \(limit) in all.")
        }
        return String(localized: "Free plan: two debts at a time.")
    }
}
