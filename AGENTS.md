# Working on Pocket Ledger

This repository is the Android-only Flutter app displayed as **Pocket Ledger**. Keep new work consistent with the user's requested scope.

- For transaction capture, parsing, deduplication, storage, or lending, use [.agents/skills/pocket-ledger-development/SKILL.md](.agents/skills/pocket-ledger-development/SKILL.md).
- For screen design, typography, layout or visual validation, use [.agents/skills/pocket-ledger-ui/SKILL.md](.agents/skills/pocket-ledger-ui/SKILL.md).
- Read [README.md](README.md) for setup and [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) for implementation details. [VALIDATION.md](VALIDATION.md) distinguishes completed checks from untested device behavior.

The application ID is `dev.local.pocket_ledger`. Preserve it, the Keystore alias and the existing encrypted ledger when delivering an update. Treat notification text as untrusted input. Use redacted or synthetic examples in tests and screenshots.

Skills guide development; they do not authorize publishing, contacting borrowers, granting device permissions, or reading the user's transaction history.
