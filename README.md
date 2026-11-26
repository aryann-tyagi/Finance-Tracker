<div align="center">

# Pocket Ledger

**A quieter way to keep track of your money.**

Income, expenses and money lent — together in a private, on-device Android ledger.

![Android 8+](https://img.shields.io/badge/Android-8.0%2B-244D3C?style=flat-square)
![Flutter](https://img.shields.io/badge/Flutter-3.29.3-244D3C?style=flat-square)
![Version](https://img.shields.io/badge/version-0.3.0-244D3C?style=flat-square)
![Local storage](https://img.shields.io/badge/storage-encrypted%20%26%20local-244D3C?style=flat-square)

[Getting started](#getting-started) · [How detection works](#how-detection-works) · [Privacy](#privacy-by-default) · [Development](#development)

</div>

<br>

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/overview.png" width="250" alt="Overview with income, expenses and recent transactions" /></td>
    <td align="center"><img src="docs/screenshots/review.png" width="250" alt="Review inbox for an unconfirmed transaction" /></td>
    <td align="center"><img src="docs/screenshots/loans.png" width="250" alt="Lending screen showing outstanding money and a repayment date" /></td>
  </tr>
  <tr>
    <td align="center"><b>See your activity</b></td>
    <td align="center"><b>Review the details</b></td>
    <td align="center"><b>Track money lent</b></td>
  </tr>
</table>

<p align="center"><sub>Synthetic preview data. No real financial records are shown.</sub></p>

## What it does

| Feature | What you can do |
| :--- | :--- |
| **Income & expenses** | Add entries manually and review all-time recorded totals in INR. |
| **Payment detection** | Opt in to read supported notifications from bank or UPI apps you select. |
| **Recipient prompts** | Tap a payment reminder to identify who you paid. |
| **Review inbox** | Confirm unclear directions and possible duplicates before they affect totals. |
| **Money lent** | Save the borrower, amount and expected repayment date; see overdue loans and mark them fully repaid. |
| **Corrections** | Change an entry's direction, person or classification, or exclude it from totals. |
| **Private by design** | Keep encrypted records on your phone without an account, ads, analytics or a backend. |

> **Development preview:** Pocket Ledger is not connected to your bank account. Recorded totals are not a bank balance, and notification capture is not a guarantee that every transaction will be detected.

## Getting started

### Requirements

- Flutter **3.29.3** / Dart **3.7.2**, the baseline used to build this version.
- Android Studio and a configured Android SDK. This baseline compiles and targets **API 35**, with minimum **API 26** (Android 8.0).
- A compatible Java installation for Gradle; the original build used Android Studio's bundled **JDK 21**.
- An Android phone with USB debugging enabled, or an Android emulator.

```sh
git clone https://github.com/aryann-tyagi/Finance-Tracker.git
cd Finance-Tracker
flutter pub get
flutter devices
flutter run
```

If more than one device is connected, use `flutter run -d <device-id>`.

### Enable payment capture

1. Open **Settings** and read the notification-access disclosure.
2. Turn on **Allow payment detection**.
3. Select your bank and UPI apps under **Choose payment apps**.
4. Enable Pocket Ledger in Android's **Notification access** settings.
5. Allow **Recipient reminders**, or use the **Review** tab instead.

Manual entry works without notification access. Selecting an app does not guarantee that every notification format it uses is supported.

### Record money lent

Open **Loans → Lend money**, enter the amount and borrower's name, then select the expected repayment date. You can also classify an existing outgoing transaction as **Money lent**.

Lent money stays separate from expenses. After the full amount is returned, open the loan and enable **Fully repaid**. This updates the loan's status; it does not create an income transaction. If a repayment is detected, classify that incoming entry as **Loan / repayment received** to keep returned principal out of income totals.

## How detection works

```mermaid
flowchart LR
    A[Selected app notification] --> B[On-device parser]
    B --> C[Duplicate check]
    C --> D[Encrypted ledger]
    D --> E[Recipient reminder]
    D --> F[Flutter activity and review screens]
```

The Android listener handles capture even when the Flutter screen is closed. It checks the selected app before extracting text. Parsing happens in memory; raw notification text is not retained.

| Example wording | Interpretation |
| :--- | :--- |
| `Asha paid you ₹500` | Incoming income |
| `You paid ₹500 to Asha` | Outgoing expense |
| `INR 500 debited from a/c XX1234` | Outgoing expense |
| `INR 500 paid` | Unclear direction; review required |
| Pending, failed, OTP or collect-request messages | Not recorded as successful payments |

Matching transaction references help reconcile repeated alerts. Similar amounts close together are flagged for review rather than silently discarded. Corrections preserve the user's chosen details when another matching observation arrives.

**If a UPI app sends no outgoing-payment notification, Pocket Ledger cannot detect that payment from that app.** A readable debit notification from a selected bank app may provide the signal instead. Direct SMS reading and bank API integration are not implemented.

## Privacy by default

- **Local processing:** no account, backend, analytics or notification uploads.
- **Encrypted records:** AES-256-GCM, with an Android Keystore-protected key and atomic writes.
- **Minimal access:** notification-listener access and permission to show the app's own reminders. No SMS, contacts, accessibility, overlay or location permission.
- **Private presentation:** generic lock-screen reminders and protected app screenshots/previews.
- **Explicit control:** opt-in capture, selected apps, pause and delete-all controls.
- **No release networking:** the release manifest has no Internet permission. Debug/profile builds retain Flutter's development networking permission.

**There is currently no backup or export. Uninstalling the app or clearing its data permanently removes the ledger.** Notification access is broad at the Android level even though the app filters selected sources. See [the implementation notes](docs/DEVELOPMENT.md#security-and-permissions) for the encryption model and its limits.

## Development

```text
lib/
  main.dart                 Screens, forms and navigation
  design.dart               Shared colors, typography and UI components
  ledger.dart               Models, formatting and totals
android/app/src/main/kotlin/dev/local/pocket_ledger/
  MainActivity.kt           Flutter bridge and permission routes
  PaymentListener.kt        Notification capture and reminders
  FinanceCore.kt            Parsing and duplicate matching
  LedgerStore.kt            Encrypted storage and serialized writes
  LoanDetails.kt            Borrower and repayment-date validation
test/                       Flutter, feature and visual tests
android/app/src/test/        Native parser and loan tests
.agents/skills/              Repository-specific development skills
docs/                       Screenshots and implementation notes
```

### Run checks

```sh
flutter analyze
flutter test
```

Native tests and Android checks, after a Flutter build has configured the local Android project:

```sh
flutter build apk --debug
cd android
./gradlew :app:testDebugUnitTest :app:lintRelease
```

On Windows, use `.\gradlew.bat` in place of `./gradlew`.

The recorded validation includes **11 Flutter tests** and **16 native tests**, covering payment direction, duplicate handling, manual corrections, lending, date boundaries and phone layouts. Visual fixtures use actual bundled fonts and synthetic records. See [VALIDATION.md](VALIDATION.md) for what was run and the limits of those checks; these counts are not a live CI badge.

### Build an APK

```sh
flutter build apk --debug
flutter build apk --release
```

APKs are written to `build/app/outputs/flutter-apk/` and are excluded from source control. The current release configuration uses a development signing key. Configure production signing, choose an appropriate application ID and recheck current Play requirements before publishing. For existing installations, preserve the application ID and signing identity to update without losing data.

### Included agent skills

| Skill | Scope |
| :--- | :--- |
| [`pocket-ledger-development`](.agents/skills/pocket-ledger-development/SKILL.md) | Notification parsing, finance invariants, duplicate handling, encrypted storage and lending. |
| [`pocket-ledger-ui`](.agents/skills/pocket-ledger-ui/SKILL.md) | The app's design system, phone layouts, accessibility checks and synthetic visual previews. |

These are project-local guidance for coding agents, not application dependencies. [AGENTS.md](AGENTS.md) explains when to use them. They do not grant permission to publish changes or access personal financial records.

## Current boundaries

- **Android only; English/INR parsing.** Other languages and currencies need additional adapters and tests.
- **Best-effort capture.** Hidden notifications, force-stop, disabled access, work profiles and device behavior can cause gaps. Dismissed history cannot be reconstructed.
- **No forced payment popup.** Recipient forms open when the user taps a reminder.
- **Manual loan settlement.** No partial repayments, automatic repayment matching or due-date notifications yet.
- **Small local ledger.** The encrypted snapshot is capped at 10,000 records; larger histories need indexed storage.
- **No automatic transfer pairing, biometric app gate, statement import or backup/export.**

## Next steps

- Expand source-specific parsing using redacted notification samples.
- Add indexed encrypted storage and authenticated export/restore.
- Support partial loan repayments and explicit payment links.
- Add optional due-date reminders and statement reconciliation.

---

Built with Flutter and Kotlin. Bundled Roboto fonts include their [license](assets/fonts/roboto_license.txt). No separate license has yet been selected for the application source.
