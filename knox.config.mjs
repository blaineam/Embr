// Knox 🦊 audit config for Embr — an offline debt-payoff planner for iPhone,
// iPad and Apple Watch. Resolved by `knox audit Embr`. This file lives WITH the
// repo so the audit surface travels with the code.
//
// LAYOUT NOTE: the git repo is NESTED (Apps/Embr/Embr) and Knox's co-located
// lookup only scans one level, so a re-export shim sits at
// Apps/Embr/knox.config.mjs. `root` is therefore pinned to THIS file's directory.
//
// WHAT EMBR IS, honestly: a SwiftUI app that stores a list of the user's debts
// — creditor names, balances, APRs, minimum payments, due dates — and projects
// two payoff plans. There is no server, no account, no analytics and no
// third-party SDK; the privacy manifest declares NSPrivacyTracking=false and an
// EMPTY NSPrivacyCollectedDataTypes.
//
// But unlike DeepSi, Embr is NOT a trivial security surface, for one reason: it
// rolled its own at-rest encryption. Debt records are AES-256-GCM sealed by
// Shared/EncryptionManager under a 256-bit key that lives in the *iCloud*
// keychain (kSecAttrSynchronizable=true) and syncs to every device on the
// account — including the watch, via a keychain access group. That key rolls
// every 90 days with transparent re-encryption of existing payloads, and the
// sealed blobs ride NSUbiquitousKeyValueStore to iCloud. Meanwhile the widgets
// read a DELIBERATELY UNENCRYPTED snapshot from the App Group container. That
// combination — hand-rolled key lifecycle, a sync boundary, and an intentional
// plaintext side-channel — is where this audit belongs.

import { fileURLToPath } from 'node:url';

export default {
  project: 'Embr',
  root: fileURLToPath(new URL('.', import.meta.url)),

  scope: [
    // The crown jewels: AES-GCM sealing + the 90-day key rotation state machine
    // (including the "previous key" that must survive a rotation and must NOT
    // outlive it).
    'Shared/EncryptionManager.swift',
    // Keychain item construction: accessibility class, synchronizable flag,
    // access group, and the delete-then-add write path.
    'Shared/KeychainManager.swift',
    // What actually gets sealed, and what gets written to iCloud KVS in the clear.
    'Shared/DebtTracker.swift',
    'Shared/KeyValueStoreProtocol.swift',
    'Shared/DebtModel.swift',
    // The intentional plaintext side-channel: the App Group snapshot the widgets
    // read. Verify it holds only what a lock-screen widget must render.
    'Shared/WidgetSnapshot.swift',
    'Shared/WidgetTimelineBuilder.swift',
    'Shared/WatchComplicationFormat.swift',
    // Deep links from widget taps — an untrusted string arriving from outside.
    'Shared/DeepLink.swift',
    // The Siri/Shortcuts boundary: what a caller can read or mutate without
    // unlocking or opening the app.
    'Embr/Intents',
    // Entitlement declarations across every target (App Group + KVS reach).
    'Embr/Embr.entitlements',
    'EmbrWidgets/EmbrWidgets.entitlements',
    'EmbrWatch/EmbrWatch.entitlements',
    'EmbrWatchWidgets/EmbrWatchWidgets.entitlements',
    // A test-only affordance that must not be reachable in a shipping build.
    'Embr/Testing/TestingConfiguration.swift',
    'Embr/PrivacyInfo.xcprivacy',
  ],

  focusAreas: [
    'crypto',          // AES-GCM usage, nonce handling, key derivation
    'key-management',  // the 90-day rotation, previous-key retention, keychain flags
    'data-at-rest',    // sealed blobs, the plaintext widget snapshot, file protection
    'platform',        // keychain accessibility, App Group, access group, entitlements
    'business-logic',  // intent gating; correctness of the payoff math is a QA concern
    'input-validation',// deep links and intent parameters
  ],

  threatModel: `
    What Embr holds: a complete picture of the user's personal debt — who they
    owe, how much, at what rate, and when payments are due. That is sensitive
    financial data even though it never leaves Apple's ecosystem.

    Attacker capabilities worth modelling:
      - AN ATTACKER WITH THE USER'S iCLOUD ACCOUNT (phished password, session
        token, or a device they added). This is the primary threat, because both
        halves of the secret travel through iCloud: the sealed debt payloads ride
        NSUbiquitousKeyValueStore and the AES key rides the iCloud keychain
        (kSecAttrSynchronizable=true). Ask what the encryption actually buys
        here, and whether anything (rotation metadata, KVS keys, snapshot
        contents) leaks debt structure in the clear alongside the ciphertext.
      - SOMEONE HOLDING THE LOCKED DEVICE. The widgets and the watch complication
        render balances and next-payment amounts on the LOCK SCREEN from an
        unencrypted App Group snapshot. The question is not whether that snapshot
        exists (it must — a widget cannot unlock a keychain item), but whether it
        is minimal, and whether the keychain items are pinned to an accessibility
        class that actually resists an at-rest extraction attempt.
        KeychainManager currently writes with kSecAttrAccessibleAfterFirstUnlock
        and falls back to a NON-synchronizable write when the entitlement is
        missing — examine what that fallback means for a device that later gains
        the entitlement, and for the recorded project-wide hazard that a nil
        keychain read means "locked", not "absent", and must never be treated as
        licence to generate and overwrite a key.
      - A ROTATION-TIME FAILURE. Key rotation re-encrypts every stored payload
        under a new key. An interrupted or partially-applied rotation that
        discards the previous key is indistinguishable from data loss — the
        user's entire debt history becomes undecryptable. Treat unrecoverable
        data loss as a security finding, not merely a bug.
      - A MALICIOUS OR CONFUSED SHORTCUT / SIRI REQUEST. App Intents can log
        payments and read balances without the app being opened; a widget deep
        link arrives as an untrusted URL.

    Trust boundaries:
      - iCloud (KVS + iCloud keychain) — outside the device, inside the user's
        Apple account.
      - The App Group container (group.com.blaineam.Embr) shared with the widget
        and watch extensions — the plaintext side of the wall.
      - The keychain access group shared with the watch app.
      - The App Intents / deep-link boundary.

    Crown jewels:
      - The AES-256 data key and its rotation history.
      - The debt records themselves (balances, APRs, creditor names).
      - The product's stated promise of "zero data collection" — anything that
        contradicts the shipped privacy manifest is a finding.
  `,

  acceptedRisks: [
    { id: 'accepted.widget-snapshot-plaintext', note: 'The App Group widget snapshot is UNENCRYPTED on device by design: a widget extension cannot unlock the iCloud-keychain key, so an encrypted snapshot would render nothing. Do not flag its existence. DO flag it carrying more than a lock-screen widget needs (e.g. full creditor lists, APRs, or complete payment history rather than the next payment and a progress value), or being written without file protection.' },
    { id: 'accepted.icloud-sync-by-design', note: 'Automatic cross-device iCloud sync (KVS for data, iCloud keychain for the key) is a headline product feature. Do not flag "data is synced to iCloud" as a finding on its own. DO flag anything that puts PLAINTEXT debt data into KVS, or that weakens the keychain item so the key is easier to extract than the ciphertext it protects.' },
    { id: 'accepted.no-backend-no-network', note: 'Embr has no server, no account system, no analytics and no third-party SDK; there is no outbound network code in the app targets. Do not invent transport-security findings. A network call discovered in the app IS a real finding — it contradicts the shipped privacy manifest.' },
    { id: 'accepted.first-party-crypto-review-limit', note: 'The AES-GCM sealing and the 90-day rotation are hand-rolled on CryptoKit. Knox is a first-line audit: report nonce reuse, key reuse, missing authentication, or rotation paths that can strand ciphertext, but do NOT certify the construction as correct — escalate genuine uncertainty as "needs specialist review".' },
  ],

  contextDocs: [
    'README.md',   // states the intended data flow: AES-GCM → iCloud KVS, key in iCloud keychain
    'CHANGELOG.md',
  ],
};
