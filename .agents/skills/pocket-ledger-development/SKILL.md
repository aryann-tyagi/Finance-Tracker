---
name: pocket-ledger-development
description: Extend or debug Pocket Ledger's Flutter-to-Kotlin transaction capture, classification, deduplication, encrypted storage and lending. Use for this repository's finance behavior, not general financial advice or unrelated Flutter apps.
---

# Pocket Ledger development

Read the repository README and the relevant implementation before editing. The Flutter app calls `dev.local.pocket_ledger/ledger`; Android owns persistence and background notification capture.

## Code map

- `lib/ledger.dart`: integer-paise model, formatting, totals and loan status.
- `lib/main.dart`: screens, forms and bridge calls.
- `android/app/src/main/kotlin/dev/local/pocket_ledger/FinanceCore.kt`: parsing and matching.
- `LedgerStore.kt` in the same folder: encrypted snapshot, serialized writer and record updates.
- `LoanDetails.kt`: native borrower/date validation.
- `PaymentListener.kt`: source allowlist, notification extraction and recipient reminders.
- `MainActivity.kt`: bridge argument validation, permission/settings routes and reminder navigation.

## Behavior to preserve

Amounts are integer paise, never floating-point currency. Posted entries enter totals; review and ignored entries do not. Loans, transfers and refunds are distinct classifications. Outgoing loans require a borrower and a date; `dueDate` is a calendar string, not a UTC instant. A loan is overdue after its due day, and fully repaid loans leave the outstanding total. Marking fully repaid does not create income or match an incoming transaction automatically.

Determine payment direction from who paid whom. Google Pay's `Asha paid you ₹500` is credit; `You paid ₹500 to Asha` is debit. Paid/sent alone is insufficient. Unknown/conflicting direction stays in review. Keep failed, pending, OTP and collect-request examples in regression coverage when changing detection.

Reliable references and compatible direction/amount/account hints support exact matches. Amount/time similarity is a review flag, not permission to delete a record. A correction preserves the observed direction for later matching. Replayed observations must not overwrite a user's classification, recipient, repayment date or repaid state.

Use the existing serial writer for both bridge and listener changes. Keep records encrypted with Keystore-protected AES-GCM. Do not log or persist raw alerts to solve a parsing bug; request a redacted sample. Loading errors must not reset data. Adding fields requires defaults for old entries, bridge validation and corresponding Flutter fields. Avoid changing the application ID, encryption alias or backup policy as incidental cleanup.

## Validation

Run `flutter analyze` and `flutter test` for Flutter changes. Run `:app:testDebugUnitTest` through the Android Gradle wrapper for native rules; build the relevant APK for bridge, manifest or Kotlin changes. Add regression cases for the actual bug, including its nearest opposite (incoming versus outgoing, duplicate versus legitimate second payment).

Use `VALIDATION.md` to report exactly what was tested. Mocked bridge tests are not physical-device proof of Keystore persistence or notification delivery. A notification-only parser cannot detect a payment that produces no readable alert. Do not add SMS/accessibility/network access implicitly to conceal that limitation.

When an update to a connected phone is authorized, use an in-place install with the same signing identity. If an installation fails, diagnose it; do not uninstall or clear data to make it succeed.
