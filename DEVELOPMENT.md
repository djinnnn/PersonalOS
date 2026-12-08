# PersonalOS — public development status

## 2026-12-08: local source preview

The existing SwiftUI/SwiftData project is locally buildable and runnable. This is not complete V1 acceptance. Keep the lightweight, native-first architecture; continue the existing implementation. CloudKit is deferred, not removed from the product requirements.

| Area | Observed result |
|---|---|
| Environment | Apple Silicon, macOS 26.5.2, Xcode 26.6; iPhone 17 Pro simulator on iOS 26.5 |
| Mac native app | Built, installed with local ad-hoc signature, and actually launched |
| iPhone | Simulator build and UI runs passed; device SDK compilation passed; physical installation unverified |
| Core | 4 distinct tests passed |
| SwiftData | 19 distinct tests passed, including failure rollback and previous-schema migration |
| Mac UI | 5 distinct flows passed across main and focused reruns |
| iPhone simulator UI | 5 distinct flows passed across main and focused reruns |
| Icon | Final Mac/simulator builds passed; installed Mac icon inspected |
| CloudKit / EventKit / notification delivery | Not verified; cloud work deferred |

These are 33 distinct passing tests, not a claim that the last selected UI run ran all tests. Native UI coverage includes exact original-text retention through relaunch, goal editing/cancel, category/JSON validation and undo, independent plan history and actual edits, timer pause/relaunch/resume/extend/end, and separate task completion. Diagnostic logs and recordings are retained locally and excluded from the public source package.

### Fixes included in this preview

- Fixed a native timeline compilation error, Mac menu-bar startup refresh loop and clearing unsaved capture input after persistence failure.
- Added targeted rollback, stable category IDs, color inheritance/overrides and idempotent task extraction.
- Fixed retrying a failed plan insertion; plan revisions now preserve prior editable fields and skip no-op edits. Running actual segments require timer actions before ordinary editing.
- Added persisted timer sessions with separate actual segments, paused-gap exclusion and budget extension independent of plans/estimates. Task completion timestamps remain stable through unrelated edits.
- Migration from the frozen previous schema preserved a nonempty fixture (4 records / 2 categories), IDs, original Unicode/whitespace, legacy colors and an ongoing timer. Missing old completion dates remain unknown.
- Fixed Mac smart quotes corrupting pasted JSON. Test input/selection issues were fixed separately; failed runs were followed by focused native reruns.
- Packaged a native asset-catalog app icon for both targets without adding runtime dependencies.

### Next local acceptance

Complete timeline/color-mode visual coverage, then actual system-notification delivery and dedicated Calendar/Reminders permission/publication tests. Physical iPhone, cross-device sync, full backup/recovery, older OS/Intel compatibility and prolonged use remain open. Do not equate code presence, a simulator run or a screenshot with full feature acceptance.

## Acceptance checklist (mark only with observed evidence)


### Local app and UI
- [x] Mac native build, local deployment and actual launch; right-side window observed alongside another app.
- [ ] Mac pin/unpin, resize, compact/expanded and multiple-display interaction acceptance.
- [x] iPhone local build, simulator launch, text capture and goal editing.
- [ ] iPhone actual device installation, launch and usable editing.
- [x] Multiline/Unicode original capture persists verbatim; conservative local classification does not alter the source; relaunch retains records; injected save failure can retry safely.
- [x] Manual JSON classification: reject invalid/unknown IDs, apply/undo metadata and verify original preservation end to end on Mac and simulator. No external AI call tested or made.
- [ ] Multiple subjects, distinguish idea vs committed task, no duplicate extraction; local capture works with no AI/network.
- [x] Local extraction is idempotent per source; ambiguous category matches stay unclassified and no task is created automatically. Full multi-subject annotation remains open.
- [ ] Add/rename/archive category and HEX color; parent/project overrides and view mode consistency; no orphaned records.
- [x] Category add/rename/archive and invalid HEX rejection passed in both native UIs; stable associations survive relaunch. Dynamic parent/project color rules and rollback passed model tests. Full visual mode/palette/filter matrix remains open.
- [ ] Goals always visible, weekly priorities, project/Notion link, task state/estimates and accurate completion date.
- [x] Exact local task completion timestamp is independent of timer end and unrelated edits; legacy unknown dates remain unknown. External reminder import is compile-checked only.
- [ ] Timeline day/3/7/month; shared time scale, overlaps, now line, all-day/time-zone/DST, drag/resize and conflict warning; plan edit retains revision, actual remains independent.
- [x] Plan revisions preserve prior editable fields, no-op saves add no revision, failed saves roll back, actual edits remain independent; model tests and Mac/iPhone simulator UI passed. Broader timeline interaction remains open.
- [ ] Timer start/pause/extend/end, multiple sessions, overrun notification, accurate totals, task completion independent.
- [x] Local start/pause/resume/extend/end, paused relaunch, separate completion and multiple actual segments tested on Mac and simulator; deterministic duration/notification-deadline model tests passed. Actual OS notification delivery remains open.
- [ ] Daily/weekly/monthly snapshots, category/project totals match records; missing data labeled; suggestions don't silently modify history.
- [ ] Shortcut, menu bar, widget, login behavior, voice capture, accessible visual layout.

### Apple permissions and calendar/reminders
- [ ] Dedicated disposable calendar/list selected; authorization denial handled without losing app records.
- [ ] Read fixed events; confirmed write one linked plan/event, repeat same publication without duplicate; edit/update, external edits/deletions/conflict response; no unrelated records changed.
- [ ] Optional actual-record calendar, category mapping, alarms; reminder completion from either side syncs and avoids duplicate writes.
- [ ] Test cleanup done with approval. No real schedules modified during testing.

### Mac/iPhone sync (V1 gate)
- [ ] Configure valid bundle IDs, signing, entitlements and shared private CloudKit container; same iCloud account; verify real Mac and iPhone build/install.
- [ ] Mac create raw record/goal/category/timeline -> iPhone read, original preserved and color correct; iPhone edit task/status -> Mac read.
- [ ] Offline capture both sides then reconnect; simultaneous edit, deletion/archive and plan revision preservation; no lost/duplicated IDs.
- [ ] Timer handover, duplicate active session/notification and event publication behavior; timezone handling.
- [ ] Sync errors visible, recovery and device reinstall/restore; explicit local/cloud migration and backup/export test. Do not substitute a simulator for real cross-device verification.

### AI (V1 gate for normal all-in-one use)
- [ ] Secure optional authorized provider and clear data scope/cost; save first then classify, validate result, retry safely, no overwrite of original. No mandatory external app switching.
- [ ] AI suggests schedule and review from correct local records; no unsupported conclusions or autonomous destructive changes. User confirms important calendar writes/goal changes.
- [ ] Offline/no key/error mode remains usable. Verify automatic behavior subject to iOS background execution constraints and any approved scheduler; never claim unsupported always-on AI.


## Recording future work

Append the date, changed files, environment/commands, actual results, defects fixed and remaining limits for each stage. Preserve records across migrations. Do not publish personal records, raw desktop diagnostics, signing material or credentials.
