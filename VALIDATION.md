# Delivery validation — 23 November 2026

## Repository preparation — 26 November 2026

- Re-ran `flutter analyze` (no issues), `flutter test` (11 passing) and `:app:testDebugUnitTest` (16 passing).
- Both project-local skills pass the skill frontmatter/name validator.
- Checked tracked Markdown/image links, source exclusions and common credential patterns. Local SDK paths, environment files, keystores, APKs, build caches and generated plugin registrants are excluded.
- Included the Gradle wrapper with the Unix launcher executable, bundled font license and synthetic screenshots. Added no application runtime dependencies or new permissions.

## 0.3.0 interface checks

- Debug and release APK builds passed for version 0.3.0 (code 4). After the user reconnected the I2304 phone, the update was installed with `adb install -r` without uninstalling or clearing data. Installation returned Success; launch, installed version 0.3.0 (code 4), and a running app process were verified. The on-phone appearance has not been visually inspected by the assistant.
- `flutter analyze`: no issues.
- Flutter tests: 11 passed, covering existing payment editing/lending and new 320 × 740 layout checks at 1.6× text scale across all four tabs.
- Rendered and visually inspected Overview, Review, Loans, Settings and the entry form at 390 × 844 using the bundled Roboto font and real Material icon font. Refreshed golden baselines. These previews contain synthetic records, not user financial data.
- UI introduces no runtime dependency, permissions or storage migrations. Native loan/payment rules are unchanged from 0.2.0. The only native resource additions are an adaptive app icon and its colors/vector.

## 0.2.0 lending checks

- Debug and release builds succeeded. Installed version 0.2.0 (code 3) on the user's I2304 with `adb install -r`, preserving app data; installation returned Success and the app launched. Installed version was verified.
- `flutter analyze`: no issues.
- `flutter test`: 10 tests passed, including lending on a 390 × 844 phone layout, required borrower/date validation, date selection passed through the native bridge, reopening a loan, marking it fully repaid, outstanding totals and overdue date boundaries. Refreshed the activity golden for the new Loans tab.
- `:app:testDebugUnitTest`: 16 tests passed (12 payment tests and 4 loan validation tests). Native validation rejects missing borrower/date, impossible dates and lending metadata on non-lending entries; permits legacy exclusion and past-due loans.
- `:app:lintRelease`: completed with no errors.
- Flutter persistence tests use a mocked bridge. Native tests exercise loan validation, not a full Keystore/storage instrumentation cycle. Partial repayments, automatic repayment linking and due-date notifications are not implemented.

## 0.1.1 regression checks

- Confirmed the reported wording: Google Pay “xyz paid you [amount]”. The parser previously used paid/sent as direction-independent outgoing keywords.
- `flutter analyze`: no issues after correction.
- `flutter test`: 7 tests passed, including changing a saved expense to incoming income and requiring explicit confirmation for unknown direction.
- `:app:testDebugUnitTest`: 12 tests passed. Added incoming paid-you/sent-you/to-you variants, explicit outgoing variants, ambiguous/conflicting direction, and deduplication after a manual correction.
- `:app:lintRelease`: completed successfully with no errors.
- Debug and release APK builds succeeded for version 0.1.1+2. Updated the connected I2304 phone using `adb install -r` without uninstalling or clearing data; installation returned Success, launch succeeded, and the installed version was verified as 0.1.1 (code 2).
- Existing records require user correction because original notification text is not retained. No automatic history rewrite is performed.

The initial 0.1.0 build and launch were subsequently verified on the user's physical I2304 phone using Flutter. Payment ingestion was then exercised by the user, who reported this direction bug. That is not a full end-to-end acceptance test of every notification format or storage/recovery scenario.

The checks below describe the original 0.1.0 delivery.

## Passed

- `flutter analyze`: no issues.
- `flutter test --update-goldens`: 5 tests passed. These cover paise precision and invalid input, totals and review eligibility, manual entry persistence through the bridge, reminder routing through the bridge, and a 390 × 844 phone layout including the entry form.
- `android/gradlew.bat :app:testDebugUnitTest`: 8 native Kotlin tests passed, 0 failures/errors. Covered debit/credit parsing, Indian numeric grouping, balance handling, failure/pending/OTP/request rejection, ambiguous amounts, refund review, reference scope, account conflicts, strong matches and possible duplicates.
- `flutter build apk --debug`: successful.
- `flutter build apk --release`: successful. Universal preview APK includes arm64-v8a, armeabi-v7a and x86_64. Minimum Android API 26; compile/target API 35. Version 0.1.0+1.
- `android/gradlew.bat :app:lintRelease`: successful, no errors. Four warnings: three synchronous preference commits performed on the background writer, and the generated template's redundant v21 drawable resource folder.
- APK permission inspection: POST_NOTIFICATIONS plus AndroidX's app-scoped, non-exported receiver permission. No INTERNET, READ_SMS, contacts, accessibility, overlay, storage, location, foreground-service or full-screen-intent permission in the delivered release variant.

## Limits of this validation

No Android device or emulator was connected. Notification listener grant/revoke, actual bank/UPI formats, OS lifecycle behavior, Keystore persistence and recovery, backup exclusions, lock-screen presentation and cold-start native reminder routing have not been exercised end-to-end on a phone.

Flutter tests use a mocked native bridge; the native tests exercise the parser/matcher, not Android storage/services. The golden image uses Flutter's test font and is a layout-test baseline, not a product screenshot. No real financial data was used.

The APK is a locally signed development preview built in release mode, not a store-ready release. Configure production signing and review current target SDK/Play requirements before publishing. The starter intentionally has no backup/export; clearing app data or uninstalling loses records.

## Environment

- Flutter 3.29.3, Dart 3.7.2.
- Android Gradle Plugin 8.7.0, Gradle 8.10.2, Kotlin 1.8.22.
- Android Studio bundled JDK 21.
- Existing Android SDK supplied sufficient build components. Flutter Doctor reported missing SDK command-line tools and unknown license status; the configured local builds nevertheless succeeded. No license agreement was accepted by the assistant.

Follow the physical-device checklist in README.md before relying on captured transactions.
