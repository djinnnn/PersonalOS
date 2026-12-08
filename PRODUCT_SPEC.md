# Personal OS — V1 product specification

Status: product requirements as of 2026-12-08. This is a product target, not a claim that features have been implemented. Later user-approved changes supersede this document. Phase labels below are proposed delivery order, not cuts to V1.

## 1. Purpose and constraints

An everyday execution hub for a single user who can become deeply absorbed in local work and lose track of longer-term goals and time. The app should reduce cognitive overhead, not add another system to maintain. It is not a medical diagnostic or monitoring tool.

- All in One: one home dashboard and one free-form capture entry; no mandatory filing, app switching or multi-level navigation to perform daily work.
- Always Visible: keep 1–2 month goals (support custom durations, monthly/quarterly) and weekly priorities in sight even when no task is due today.
- Preserve Original: AI defaults to classification and metadata only; raw input remains intact, independently stored, searchable and editable only by deliberate user action. Rewriting/reorganization is opt-in, derived content is separate.
- Plan vs Actual: retain original plans and subsequent revisions; record actual work separately. Missing records are unknown, not evidence of no work.
- Mac and iPhone are first-class synchronized clients. Apple Calendar/Reminders handle selected schedules and notifications; Notion retains detailed project materials. Avoid maintaining duplicate data manually.
- ChatGPT is the desired planning/classification assistant. This is a product preference, not a guarantee that the existing ChatGPT session or its memories can be accessed programmatically. Support manual bridge and evolve to an authorized low-friction AI adapter. No dependence on AI for offline capture or basic edits.

## 2. UX contract

### Mac
A narrow, resizable, right-edge floating desktop sidebar, optionally always on top, collapsible/pinnable, with launch at login and quick capture from a global shortcut. It should coexist with the user's research/editor/browser window. A compact menu-bar indicator shows current task, elapsed or remaining budget, and next event. A full expanded dashboard stays in the same workspace; details use inline expansion or an accessible overlay, not mandatory page navigation. Desktop widget shows key goals/tasks when the window is hidden; widget is supplementary and not the full text editor.

Sidebar order: header/sync and pin state; visible long-term goals; weekly priorities; today To-do; compact vertical timeline with current time and next event; current task/remaining time; persistent free-form input and Save original / AI classify. Provide direct access to expandable projects and reviews. Allow enough vertical space/scrolling for arbitrary content; keep the core goals and capture entry readily visible. Avoid intrusive notifications and preserve focus. Use muted, user-defined color blocks, legible text, restrained separators, light/dark appearance.

### iPhone
Same underlying records and permissions, compact single-page layout with goals, today tasks, vertical timeline, quick entry, reviews, and expandable project details. Full read/write, not a read-only companion. Support native dictation/voice entry, home-screen widget and system notifications. Day timeline is vertical; multi-day view can horizontally scroll; plan/actual comparison remains accessible. Editing and capture remain possible offline.

## 3. Functional requirements

### F01 — Inbox and AI classification
- Store arbitrary free text including multiline ideas, notes, diary, work progress, tasks, events, learning material and Notion URLs; no need to choose category first.
- Maintain original text, timestamp, stable ID and separate AI metadata (kind, category, project/goal links, tags, possible dates). Use existing taxonomy and IDs where possible; uncertain associations remain unclassified or suggested; do not manufacture new categories automatically. User can correct, reject or undo classifications.
- Modes: classify only (default); extract candidate tasks/events while retaining source; deeper organization/planning only on explicit request. When a record contains several subjects, support annotations/derived links or candidate items without splitting or replacing the original. Do not treat tentative wishes or feelings as committed actions.
- Save before AI calls; no network/key available must never block capture. Use structured validated outputs, avoid accidental duplicate tasks. Preserve source references. No raw private logs sent without authorized scope.

### F02 — Goals and weekly priorities
- Goal text, period/deadline, priority, related projects, milestones, recent progress, next action. Goals must remain readily visible independent of today's tasks. Weekly priorities are actual planned outcomes, not merely all items due this week.
- Link tasks, execution records, and reviews to goals. Surface neglected goals based on recorded activity; distinguish lack of data from confirmed stagnation. Threshold and reminders configurable.

### F03 — Projects and Notion
- Project name, linked goal/category, status, stage, deadline, weekly outcomes, next action, last progress, cumulative recorded time, original Notion page URL.
- One-click link to Notion; no requirement to import all pages or replicate project management. Optional authorized reading later, if needed. No fabricated links or states.

### F04 — Tasks
- Today/this week/future/unscheduled/completed; repeats where needed. States: unscheduled, planned, in progress, paused, completed, deferred, cancelled. Track changes, due and scheduled dates separately, estimates, project/goal/source and actual sessions.
- Completing a task and ending a timer are separate actions. Tasks may have multiple sessions. Defer or adjust without losing history. Minimal user input, inline controls, filter/search/archived history.

### F05 — Timeline (core UI)
- Apple Calendar-like vertical time axis, hour/half-hour ticks, now line, automatic navigation to nearby time. Day, 3-day, 7-day and month views (month for overview/milestones). Support compact sidebar and expanded calendar; do not substitute a static list for the timeline.
- Plan, Actual, and side-by-side comparison modes; in compare mode columns share the same time scale so block heights reflect duration. Display gaps, overlaps, all-day items, actual vs. budget, and meaningful labels. Handle time zones/DST and overlapping blocks.
- Create, move, resize, drag and copy time blocks; warn about conflicts, show external fixed events and free time. Plan several days ahead, leaving buffer. AI suggests schedules from deadlines/priority/effort/availability; user confirms before publishing. Preserve baseline/revisions, never overwrite plans with actuals.

### F06 — Time and execution tracking
- Start/pause/resume/extend/end, manual correction, current elapsed/remaining time and next task. Persist timestamps, account for interruptions, multiple sessions, and device switching. Avoid duplicate active sessions and notifications across devices.
- Notify at planned end/overrun and ask whether to continue, pause or reschedule (no forced interruption). Record actual duration and optional result; user can mark task complete separately. Keep actual time distinct from scheduled time. No real-time screen/keyboard monitoring.

### F07 — Apple ecosystem
- EventKit native authorization, read relevant calendar events, publish confirmed time blocks/milestones/deadlines/important events to selected writable calendar. Optional separate actual-record calendar. Reminders for selected dated tasks, with completion state sync.
- Bidirectional updates for linked items, stable identity mapping, no duplicate creation, clear deletion/conflict policy, distinguish external calendar data from app-owned events. Reconcile external changes without silently erasing plan history. User selects sync destinations; no blanket writes to personal calendars. Persist selections where feasible. Category-to-calendar mapping for Apple color constraints.
- Apple Calendar/Reminders and private CloudKit are different sync mechanisms. Do not mirror the entire calendar in CloudKit or confuse event publication with app-data replication.

### F08 — Reviews
- Daily: actual accomplishments, planned vs actual time, deviations, unfinished tasks and next-day suggestions. Weekly: category/project/goal time budgets vs actual, key outputs, neglected goals and next-week priorities. Monthly overview for longer goals.
- Persist review snapshots, dates and supporting records. Local deterministic statistics first; AI interpretation and next plans optional/authorized. Unknown time is unrecorded, not automatically wasted. Reviews should be available inside the same dashboard. Default reminder suggestions: daily 22:30, weekly Sunday 20:00; changeable.

### F09 — Proactive cues
- Show long goals at start of day; midday progress check, late-afternoon missed-item check, evening review, weekly review, deadline reminders, estimated-end alert and stale-goal cue. Proposed default checks: 09:00/13:00/18:00/22:30, Sunday 20:00; configurable, avoid notification fatigue. Proposed three-day goal threshold configurable by goal.
- Distinguish local notification, scheduled AI report, and in-app live analysis. Do not promise AI background execution while apps are suspended; any true scheduling requires supported mechanism/authorization. No assumption of observing the user's activity without records.

### F10 — Categories and colors
- User-defined categories and nested subcategories; add, rename, reorder, archive, safe deletion/reassignment. Categories, projects and tags are independent.
- Color palette and arbitrary HEX; child/project inherits parent by default and may override; changes should propagate when not overridden. Stable IDs; archive must not orphan historical stats. Primary color applies consistently to goals/tasks/timeline/review.
- Timeline color by category (default), project or status; same item retains its category/project identity when switching mode. Filter categories without losing data. Both devices sync taxonomy, color and shared settings. Plan/actual distinction by column/header rather than overriding project colors. Apple calendar mapping is configurable and may differ from internal color flexibility.

## 4. Data and architecture

Retain the existing shared SwiftUI project and local Swift package. Proposed native-first architecture:
- SwiftUI shared application, small AppKit/NSPanel or equivalent Mac shell for floating behavior, WidgetKit optional presentation extensions.
- SwiftData local durable store, private CloudKit container for app record synchronization. Same account, stable IDs, explicit schema evolution, offline queue/state, conflict policy and export/restore path. Do not silently drop data or promise real-time replication.
- EventKit and UserNotifications for native calendar/reminder/notification support. Notion URL only initially.
- One small AI adapter (manual ChatGPT bridge already present; automatic authorized provider is a separate milestone). Use minimal selected records plus known IDs, validated typed outputs, user control for important writes. Direct provider connection from personal device if secure and appropriate; no mandatory custom server, vector DB or multiple agents. API credentials must not be hardcoded; usage/cost and privacy explicit. Existing ChatGPT memory is not automatically shared. Native background execution limits apply.
- Use local deterministic calculations for dates, color selection, time statistics, task state and sync bookkeeping. Use AI only for semantic interpretation and planning/review suggestions.
- Keep current simple record/category model until tests expose need for migration; distinguish raw records and derived metadata logically regardless of storage schema. Accurate completion timestamps, linked event IDs, plan revisions and review evidence are important; avoid redundant databases.

## 5. Suggested staged delivery, without dropping V1 requirements

A. Native build + local daily workflow: Mac launch, core sidebar, Inbox, taxonomy, goals/tasks, timeline, session logging, local durable storage. Test iPhone local build early. Fix defects before expanding.
B. Cross-device + Apple integration: signed CloudKit Mac/iPhone on real devices, offline/merge/recovery tests, EventKit read and confirmed publication, idempotence, reminder completion sync, safe local-to-cloud onboarding. This is a V1 gate, not an optional add-on.
C. Low-friction AI + review: automatic classification with opt-in, local fallback, goal-linked suggestions, reviews, scheduling and configurable prompts. Manual bridge is only a transition; avoid requiring copy/paste in normal daily usage.
D. Polish and full V1 acceptance: expanded timeline/month/dragging, global shortcut, widgets, login startup, complete sync/conflict behavior, visual accessibility, export/recovery. Implement only as needed for the accepted requirements and confirm any proposed deviation.

See DEVELOPMENT.md for current implementation facts, acceptance tests and the next action. No claim of actual installation or access to private data is made by this specification.
