//
//  AboutView.swift
//  Embr
//
//  Embr is a utility, not a game, and it had been wired like one: the only
//  MillerKit surface was `SupportSection`/`LoveThisAppSection` pinned to the
//  bottom of the portrait debt list. That made them unreachable in the three
//  states people actually hit — a fresh install with no debts, landscape/iPad,
//  and anyone who doesn't scroll past every debt card. This is the utility
//  treatment: one About & Support screen, reachable from the header in every
//  state, holding the version, the feedback rows, and the rating ask.
//

import SwiftUI
import MillerKit

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    private var suite: SuiteStore { .shared }

    var body: some View {
        NavigationStack {
            // A Form, so MillerKit's `Section`-based blocks render properly —
            // outside a Form or List a SwiftUI Section collapses to nothing,
            // silently. All three come from MillerKit, so the version is read
            // from the app bundle (never typed in), the wording matches the
            // rest of the suite, and everything is already localized into the
            // eight languages Embr ships.
            Form {
                AboutSection(app: .embr)
                // Only when the App Store lists the plans or one is owned.
                if suite.showsEntry {
                    Section {
                        NavigationLink {
                            SuitePlansView(store: suite)
                        } label: {
                            Label("Miller Suite", systemImage: "square.grid.2x2")
                        }
                        .accessibilityIdentifier("about.suite")
                    }
                }
                SupportSection(app: .embr)
                LoveThisAppSection(app: .embr)
            }
            .task { await suite.load() }
            .navigationTitle("About & Support")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("about.done")
                }
            }
        }
    }
}

#Preview {
    AboutView()
}
