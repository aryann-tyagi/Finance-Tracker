---
name: pocket-ledger-ui
description: Refine Pocket Ledger's restrained Flutter finance UI and verify its phone layouts. Use for this app's design and visual regressions, not notification parsing or a new website.
---

# Pocket Ledger UI

Use `lib/design.dart` as the design system and `lib/main.dart` as the composition layer. Extend existing widgets before introducing another visual vocabulary.

The current design uses warm paper, dark ink and forest-green summaries. Color communicates direction, uncertainty or overdue status. Favor measured spacing, thin separators, readable typography and aligned amounts. Avoid decorative charts without meaningful data, motivational filler, gradients, glass effects, emoji labels or a new card for every line of information.

Keep amounts in the existing `money()` formatter with integer paise and Indian grouping. The overview figure is recorded income less expenses, not a bank balance. Preserve that distinction in labels. Review entries, loans and repayments need visible statuses; color alone is insufficient.

Fonts are bundled under `assets/fonts/` with their license. Do not add runtime font downloads. Keep the four navigation destinations and core tasks recognizable: record an entry, resolve a review, lend money, edit repayment details, and manage notification access.

## Layout checks

Use `test/phone_layout_test.dart` to render the synthetic fixtures with the real font and Material icon font. Inspect the generated images, not just the exit code. Check the 390 × 844 baseline and the 320 × 740 layout at 1.6× text scale. Long recipient names and large rupee amounts must wrap or adapt without obscuring actions.

Preserve scrolling when the keyboard or date picker is open. Keep controls comfortably tappable. Test both an empty ledger and populated activity, review, loans and settings screens when affected. Run existing entry/correction/lending widget tests after moving forms or controls.

Update golden baselines only for intentional visual changes after inspection. A golden fixture is a synthetic preview, not evidence of appearance on the user's physical device. Do not disable screenshot protection on real financial screens just to capture marketing images.

When preparing README images, copy only reviewed synthetic previews to `docs/screenshots/` and keep their captions honest. Do not include user transactions, phone logs or device identifiers.
