# Personal OS — repository instructions

## Read and scope
- Read `PRODUCT_SPEC.md` for the agreed requirements and `DEVELOPMENT.md` for the current stage, evidence and next action. Read `README.md` for actual build/configuration commands. Inspect the real working tree; it takes precedence over stale implementation-status reports.
- Continue the existing SwiftUI/SwiftData project. Do not start a parallel implementation, change the product direction, or silently drop a requirement. Defer features by phase, not by removing them from V1.
- The user wants minimal management overhead: one everyday interface, Mac desktop sidebar and iPhone companion, same data, original-text preservation, visible goals, shared-scale timeline, planned vs. actual records.

## Implementation rules
- Prefer Apple native APIs and shared code. No custom server, external database, vector database, agent orchestration framework, or extra dependency unless justified by a demonstrated blocker and agreed with the user.
- Save user input locally first. AI defaults to classification/metadata only; never rewrite, summarize in place, or delete the source. Suggestions, extracted tasks, approved plans and actual records are distinct. Do not turn every thought into a task.
- Keep sync and event publication idempotent where feasible. Use stable IDs and separate plan/actual history. Do not claim instantaneous sync; expose errors. Preserve existing records through migrations, and never silently fall back to an empty database or reset user data.
- Keep Notion as linked project reference, not a duplicate database. Do not require Notion or AI network access for core functions.
- Explicit consent for external AI data transfer; use an interchangeable adapter and minimal necessary context, not the entire diary or chat. Do not assume the ChatGPT subscription or personal memory is available to the app via API. Secrets belong in Keychain or an authorized secure configuration, never source control.
- Require platform permission and user approval before writing selected real Calendar/Reminders records. Test with dedicated test calendars/lists. Never modify unrelated events or ask for account passwords.

## Development workflow
- First inspect local macOS, Xcode/SDKs, XcodeGen and repository state. Build and run the existing local Mac target, fix actual failures, then verify iPhone, native permissions and CloudKit in that order.
- Use `project.yml` as the project configuration source; `scripts/verify.sh` and focused tests for regression checks. Run native builds on Apple SDKs. Verify UI and sync on real devices when available.
- Do not report a feature as verified merely because code exists or syntax parses. Record commands, device/OS, actual outcomes, blockers and next action in `DEVELOPMENT.md`; update `README.md` only for changed setup steps. Update the spec only for user-approved changes or clearly marked proposals.
- Work incrementally, preserve uncommitted user changes, and keep the working tree reproducible. Request user interaction for unavoidable system permissions/signing. Do not publish private source, logs, or conversation history.
