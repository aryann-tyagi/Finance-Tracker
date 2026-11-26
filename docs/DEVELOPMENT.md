# Pocket Ledger — Flutter Android starter

An Android-only personal finance MVP. Flutter renders the app. A small Kotlin bridge owns notification capture, parsing, reconciliation, encrypted storage and recipient reminders. It does not require a running Flutter screen to capture notifications.

## 0.3.0 visual refresh

Rebuilt the Flutter presentation around a warm paper background, forest-green summaries, bundled offline typography, tabular amounts with Indian digit grouping, and transaction rows separated by fine rules. Overview explicitly distinguishes recorded income less expenses from a bank balance. Loans separate outstanding and repaid entries. Review and Settings share the same spacing and typography; entry forms have consistent fields and controls. Added a native adaptive ledger icon.

No storage, parsing, permission or repayment behavior changes in this update. Fonts are bundled with their license; the UI does not fetch fonts or add a network dependency. Visual fixtures use synthetic data and actual bundled fonts. Existing features remain covered by the regression suite.

## 0.2.0 lending

Open **Loans → Lend money**, enter the amount and borrower's name, then choose the expected repayment date. Alternatively select **Money lent** under Classification on an outgoing manual or detected entry. Both borrower and date are required to save a posted loan.

The Loans tab shows outstanding principal, expected dates, overdue loans and fully repaid loans. Dates are calendar dates (YYYY-MM-DD), so timezone changes do not shift the agreed day. A loan becomes overdue the day after its due date, using the device's local date. Past dates are permitted for recording an existing overdue loan.

Open the loan to change its expected date or turn on **Fully repaid** after the entire amount is returned. This status is reversible and only tracks settlement; it does not create another cash transaction or income. If a repayment notification is detected as income, classify that incoming entry as **Loan / repayment received** to keep returned principal out of income totals. This version does not automatically link repayments, handle partial repayments, send due-date notifications or contact borrowers.

The encrypted record gains optional `dueDate` and `repaid` fields. Older entries load unchanged; old outgoing Loan entries appear in Loans and request a date when edited. Excluded/review entries do not enter the outstanding total. Changing a loan to another classification/direction clears lending metadata on save. Duplicate observations preserve saved borrower, date and repayment state.

## 0.1.1 correction

Google Pay messages such as “xyz paid you ₹500” are incoming income. The original parser incorrectly treated “paid” as an outgoing keyword. The updated parser uses the recipient/actor wording; unclear or conflicting direction is kept unclassified in Review and excluded from totals until you choose Incoming or Outgoing.

To correct an existing entry: tap it, choose **Incoming**, keep **Income**, and save. You can now change direction on any saved entry. Existing records are not automatically reclassified because raw notification text is deliberately not stored. Updating the APK in place preserves the ledger and its encryption key; do not uninstall or clear app data.

## Run

Open this folder in Android Studio or VS Code with Flutter support. Use Flutter 3.29.3 / Dart 3.7.2 or a compatible newer stable version, a configured Android SDK, and Android 8.0 (API 26) or later. This project was generated with the installed Flutter toolchain; its compile/target baseline is API 35. Recheck Play target requirements before publishing.

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

Connect an Android phone with USB debugging enabled, or start an emulator. For native parser tests, run from `android/` with `JAVA_HOME` pointing to Android Studio's JDK:

```powershell
.\gradlew.bat :app:testDebugUnitTest
```

Build a development APK with `flutter build apk --debug`. The template's release configuration also uses a development signing key: configure your own signing before distribution. Debug/profile variants have the standard Flutter INTERNET permission for development tooling; the main/release manifest has no INTERNET permission. There is no app networking code.

## First use

1. Add an income or expense manually from Activity. Amounts are stored as integer paise.
2. In Settings, read the disclosure and enable payment detection.
3. Choose the bank/UPI apps to monitor. The app starts with an empty selection.
4. Open Android notification-access settings and enable Pocket Ledger.
5. Allow recipient reminders separately. You may instead use the Review tab.
6. After a supported payment notification arrives, tap the reminder to name the recipient. A detected name is a suggestion you explicitly accept.

Notification access is broad at the OS level. The service checks the source package before reading message text and processes only selected apps. Pausing capture stops processing, but revoke Android notification access separately if you want to remove OS access entirely.

## Included

- Flutter Material 3 activity, review and settings screens.
- Manual INR income/expense entries; separate transfer, loan and refund classifications.
- All-time income and expense totals, excluding unconfirmed and ignored entries.
- Native notification listener with opt-in source selection and grouped-summary filtering.
- Conservative English/INR parser for clear paid/sent/debited/credited/received messages.
- Recipient notification that opens the corresponding record, including on cold launch.
- Strong-reference reconciliation and review of possible duplicates.
- Optional recipient names, explicit confirmation/exclusion and a persistent review inbox.
- AES-256-GCM encrypted records, Android Keystore keys, atomic file replacement and a serial writer.
- Generic lock-screen reminders, screenshot/recent-task protection, backup exclusions and delete-all.
- No account, ads, analytics, cloud service, notification text logs or runtime packages beyond Flutter.

This is a starter, not a complete bank integration. Selecting an app does not certify support for that app. No bank-specific notification templates have been validated on a real phone. English INR is the only parsing scope. Unsupported wording is ignored; use manual entry. Do not treat totals as a reconciled bank balance.

## Data flow

```text
Android NotificationListenerService
  -> opt-in + source allowlist + summary filter
  -> parse in memory, discard raw text
  -> serialized duplicate reconciliation
  -> encrypted local ledger + observation hashes
  -> ordinary Android reminder with an explicit Activity PendingIntent
  -> Flutter recipient/review form through MethodChannel
```

Capture runs on one native executor, outside the callback/UI thread. Flutter writes use the same executor. A save completes before a reminder is posted. On a crash between save and notification posting, the review inbox remains the recovery path; this starter does not guarantee notification redelivery.

`lib/main.dart` owns the screens. `lib/ledger.dart` defines the bridge models and amount validation. Native files under `android/app/src/main/kotlin/dev/local/pocket_ledger/` provide:

- `MainActivity.kt`: allowlisted bridge operations, permissions, app picker and reminder routing.
- `PaymentListener.kt`: source filtering and Android notifications.
- `FinanceCore.kt`: pure Kotlin parsing and duplicate matching, with JVM tests.
- `LedgerStore.kt`: validation, persistence, observation hashes and reconciliation.

## Duplicate rules

1. A fingerprint of source + notification key + posting timestamp + normalized text detects identical callbacks. Only the hash is stored. The last 5,000 fingerprints are retained, so this is not unlimited historical deduplication.
2. UTR/RRN/explicit UPI references are normalized across sources. Generic transaction IDs are source-scoped. Equal reference, INR amount and direction merge only when known account hints do not conflict. The original classification, recipient and excluded state survive repeat observations.
3. Equal amounts and directions within two minutes, without conflicting known accounts or references, are flagged for review, never silently discarded. This intentionally errs toward review. Confirm only when the second record is a separate payment; otherwise exclude it.
4. A reused notification key or changed posting timestamp is not sufficient to delete a new record. Different references stay separate. An update with no reference can become a review candidate rather than risk losing a real payment.

Fingerprint retention is bounded. Exact-reference matching is retained with the ledger record. Masked account suffixes are hints, not globally unique account identities. Strong references are also heuristics based on notification text; production adapters should validate bank-specific semantics, reference scope and time windows.

## Security and permissions

Required access is Android notification-listener access plus POST_NOTIFICATIONS on API 33+ for the app's own reminders. BIND_NOTIFICATION_LISTENER_SERVICE protects the service declaration; it is not requested as a user-granted runtime permission. No SMS, contacts, accessibility, overlay, location, boot receiver, battery exemption, full-screen intent or foreground-service permission is requested.

Records live in `noBackupFilesDir`. AES-GCM uses a fresh IV per write and authenticates the file format. The key is generated in Android Keystore, with hardware backing when available; hardware backing is not assumed. Both normal cloud backup and device-transfer rules exclude app data. Financial rows are never stored in plain SharedPreferences. Preferences hold only consent, selected source packages and a non-sensitive error flag.

The key does not require biometric authentication for every use, so background writes can work. This starter has no biometric app gate. Encryption does not protect an already compromised, rooted or unlocked running app. Add an app gate for viewing data separately from the capture key policy if needed.

On unreadable storage or a missing key, the app reports an error and does not reset the ledger. Delete-all is deliberate and also pauses capture. Uninstalling/clearing data loses the ledger. No export, backup or recovery facility is implemented.

The small MVP uses an encrypted JSON snapshot, capped at 10,000 records, rather than introducing an unencrypted database. Every operation reads the snapshot, so this is not suitable for large histories. For production, migrate to transactional encrypted SQLite/Room with indexed observations, versioned migrations, bounded ingestion, an outbox and authenticated export/recovery.

## Android behavior and limitations

- A notification is evidence, not proof that a payment settled. There is no bank balance API here.
- Android restricts background activity launches. The app posts a normal notification; the user taps to open the Flutter form. No overlay or forced popup is used.
- Banner visibility depends on channel importance, Do Not Disturb, lock-screen settings and device behavior. Permission denial leaves the review inbox usable.
- The system binds the notification service. No permanent foreground service or WorkManager polling is needed to listen. WorkManager, if added later, is for deferred maintenance, not immediate payment capture.
- Reconnection inspects currently active notifications. It cannot recover dismissed notifications or historical transactions; initial setup may import an older still-visible notification.
- Force-stop, OS/OEM process behavior, work-profile restrictions, revoked access and hidden/sensitive notification content can cause missed events. Android's OTP protections must not be bypassed.
- Incoming credits are initially income unless identified as a refund. The user must reclassify loans, self-transfers and other credits. Refunds/reversals are held for review. Automatic transfer pairing and reversal-to-original linking are not implemented.
- Forms let you correct direction, assign names, classify, confirm and exclude. An unknown direction must be explicitly chosen before confirming. To correct a detected amount, exclude the record and add a manual one. Dates for manual entries default to now; historical editing is a next step.
- Notification text is untrusted. Do not execute links, intents or commands from it. No payment initiation is implemented.

## Device acceptance checklist

Before real use, verify on a physical phone:

- No access granted: manual entry persists after restart.
- Capture paused/unselected source: no financial record is created.
- Accepted disclosure + selected source + notification access: supported debit creates one row.
- Reminder tap while closed and while open routes to the same saved row.
- Name assignment persists across process restart.
- Duplicate bank/UPI alerts with the same reference produce one row and one initial reminder.
- Two equal payments with different references remain separate; missing references are reviewed.
- Failure, pending, collect request, OTP and balance-only notifications do not create expenses.
- Denied reminder permission and disabled reminder channel preserve the review inbox.
- Reconnect, reboot and force-stop behavior is tested without promising delivery guarantees.
- Refunds and self-transfers are reviewed correctly; ignored records stay out of totals.
- Lock-screen content is generic; app previews and screenshots are protected.
- All data is deleted only after the in-app confirmation; capture stays paused afterward.
- Corrupted/missing storage keys produce an error rather than a silent empty ledger.

## Next increments

1. Collect redacted, opt-in notification samples from the user's actual banks/UPI apps. Build versioned per-source adapters and a multilingual fixture corpus.
2. Add indexed encrypted database storage, storage/integration tests, capture health reporting and a durable reminder outbox.
3. Add date/amount correction, categories, recurring entries, search, person history and statement reconciliation.
4. Add optional biometric viewing lock and user-controlled authenticated export/restore.
5. Add original-payment links for refunds/reversals and explicit two-sided self-transfer reconciliation.
6. Review the current Android target SDK, signing, privacy policy, prominent disclosure and Play Data Safety declarations before publishing. No store submission is included.

## Primary references

- [Flutter platform channels](https://docs.flutter.dev/platform-integration/platform-channels)
- [Android notification listener](https://developer.android.com/reference/android/service/notification/NotificationListenerService)
- [Notification runtime permission](https://developer.android.com/develop/ui/compose/notifications/notification-permission)
- [Background activity restrictions](https://developer.android.com/guide/components/activities/secure-bal)
- [Android Keystore](https://developer.android.com/privacy-and-security/keystore)
- [Backup security](https://developer.android.com/privacy-and-security/risks/backup-best-practices)
- [Android 15 notification protections](https://developer.android.com/about/versions/15/behavior-changes-all)
- [Google Play user-data policy](https://support.google.com/googleplay/android-developer/answer/10144311)

See [VALIDATION.md](../VALIDATION.md) for the exact checks run for this delivery.
