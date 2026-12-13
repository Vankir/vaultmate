# Implementation Plan: Widget UX Refactor

**Branch**: `006-widget-task-ux-refactor` | **Date**: 2026-09-19 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/006-widget-task-ux-refactor/spec.md`

## Summary

Improve the existing Android "Today" home-screen widget (tag chips, compact date+icon, High/Highest priority indicator on each row) and add a new, independent "Inbox" home-screen widget that shares the same rendering, plus a one-tap "move to Today" quick action on Inbox widget rows, plus an optional semi-transparent background for both widgets. Dark/Light theming and tap-to-complete-with-background-sync are already implemented and are preserved, not rebuilt. Technical approach: extend the existing Jetpack Glance (`androidx.glance:glance-appwidget`) widget code in `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/` with new row composables and a new `ActionCallback`, add a second `GlanceAppWidget`/`GlanceAppWidgetReceiver`/`AppWidgetProviderInfo` pair for Inbox (mirroring the existing Today widget's registration pattern), and extend the Dart-side bridge in `lib/src/core/system_widget.dart` to push a second, Inbox-scoped task payload through `home_widget` alongside the existing Today payload — reusing the vault's existing markdown read/write paths (`TaskWrapper` on native side, `TaskManager`/`AndroidTasksFileStorage` on Dart side) with no new sync channel.

## Technical Context

**Language/Version**: Kotlin (JVM target 11) for native Android widget code; Dart (SDK `>=3.0.0`, Flutter) for the app-side task data and widget-update bridge.

**Primary Dependencies**: `androidx.glance:glance-appwidget:1.1.1` (Jetpack Glance — widget UI toolkit, already in use); `home_widget: ^0.8.0` (Flutter↔native widget data bridge, already in use); `intl: ^0.20.2` (existing date formatting, reused for compact date logic); `flutter_bloc` / `provider` (existing state management, unaffected — this feature touches native widget glue and one data-bridge file, not app screen state).

**Storage**: N/A (no database). The vault's markdown files remain the sole source of truth, edited in place via the existing `TaskWrapper.updateTaskStatusInFile()`-style regex file editing (native) and `TaskManager`/`AndroidTasksFileStorage` (Dart) — this feature adds one new mutation (setting `scheduled` to today) following the same pattern, not a new storage layer. Widget-side cached state (the JSON task list Glance renders from) continues to use Glance's `HomeWidgetGlanceStateDefinition` (DataStore Preferences), already in use.

**Testing**: `flutter test`, per Constitution Principle III, for any new/changed logic under `lib/src/core` (e.g., an Inbox-tasks query helper, or Dart-side shaping of tag/date/priority data for the widget payload). There is no existing Kotlin unit-test harness for the native widget code (`android/app/src/test` does not exist today, and none of `ObsiWidget.kt`/`TaskWrapper.kt`/`TaskCheckActionCallback.kt` have tests) — this feature does not introduce one, consistent with current practice; native widget UI/interaction changes are validated manually on-device per `quickstart.md`.

**Target Platform**: Android home-screen widget surface (`minSdkVersion`/`targetSdkVersion` are Flutter-managed, not hardcoded in this repo). No iOS counterpart exists or is introduced by this feature (see Constitution Check).

**Project Type**: Mobile app (Flutter) with a native Android platform surface (home-screen widgets) — single repository, no separate backend/frontend split.

**Performance Goals**: Widget recomposition after a task action (tap-to-complete, move-to-today) should feel immediate to the user (no fixed numeric target beyond what Android's App Widget update pipeline already provides); no new goals beyond what the existing widget already meets.

**Constraints**: Actions taken on either widget MUST complete their vault file write in the background without requiring the Flutter app to be opened or foregrounded (extends the existing tap-to-complete constraint to the new move-to-today action). Widget row content must stay within Android's RemoteViews/Glance practical size limits, so metadata (chips, date, priority icon) must degrade gracefully rather than overflow. No new third-party dependency is introduced (Constitution Principle V).

**Scale/Scope**: Two widget surfaces (the existing Today widget, enhanced; one new Inbox widget), scoped to `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/` (plus new manifest/resource entries for the second widget) and `lib/src/core/system_widget.dart` (plus its two existing call sites in `vault_monitor_service.dart` and `inbox_tasks_cubit.dart`).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- **I. Local-First & Privacy by Default** — PASS. No new data leaves the device; no analytics/telemetry added. All task data displayed or acted on already lives in the local vault and widget-local cache.
- **II. Obsidian Markdown Compatibility** — PASS, with a follow-up note. The new "move to today" action introduces a new kind of in-place markdown edit (setting a `scheduled` date marker) alongside the existing status-toggle edit. Like the existing status writer, it has no fixture-based regression test today; Phase 1 design should specify the exact marker format reused (matching the Dart-side scheduled-date serialization already used by `TaskManager`) so the native and Dart writers stay compatible, and manual verification against a real vault file is included in `quickstart.md`.
- **III. Test-First for Parsing & Business Logic (NON-NEGOTIABLE)** — APPLIES to any new/changed code under `lib/src/core` (e.g., an Inbox-tasks query helper added to `system_widget.dart`/`TaskManager`). Note: the existing `getTodayTasks()`/`filterTasks()` that this feature reuses currently has no test coverage either — this plan does not need to backfill that pre-existing gap, but any *new* logic this feature adds must not repeat it. Purely native Kotlin widget rendering/interaction code (Glance composables, `ActionCallback`s) is UI/platform glue, matching the existing untested precedent of `ObsiWidget.kt`/`TaskWrapper.kt`, and is validated manually instead.
- **IV. Branch & Release Discipline** — Branch `006-widget-task-ux-refactor` was cut from `main` (this repository has no `develop` branch in practice, despite the constitution describing one — noted as a pre-existing discrepancy, not something this feature needs to resolve). No release-process changes.
- **V. Consistent State Management & Simplicity** — PASS. No new third-party dependency; reuses `home_widget`, Glance, and the existing Dart state-management patterns unchanged. The new Inbox widget mirrors the existing Today widget's structure rather than introducing a new abstraction.
- **Platform & Distribution Constraints** — Justified Android-only scope, not a new deviation: no iOS widget extension exists anywhere in this codebase today (only the cross-platform `home_widget` plugin dependency, no native `WidgetKit` target), so there is no iOS home-screen-widget surface for this feature to keep in parity with. This predates this feature; building an iOS widget extension from scratch is out of scope here and would be its own feature. All other in-app, non-widget behavior is untouched.

No unjustified violations — Complexity Tracking table is not needed.

**Post-design re-check (after Phase 1)**: `data-model.md` and `contracts/` confirm the design introduces no new entity, storage layer, or dependency — it reuses the existing `Task`/`TaskWrapper` shape, the existing `home_widget` bridge mechanism (one more key/receiver pair), and the existing file-offset-regex vault-write pattern for the one new mutation (scheduled-date write). All gate conclusions above stand unchanged; no new Complexity Tracking entries required.

## Project Structure

### Documentation (this feature)

```text
specs/006-widget-task-ux-refactor/
├── plan.md              # This file (/speckit-plan command output)
├── research.md          # Phase 0 output (/speckit-plan command)
├── data-model.md        # Phase 1 output (/speckit-plan command)
├── quickstart.md        # Phase 1 output (/speckit-plan command)
├── contracts/           # Phase 1 output (/speckit-plan command)
└── tasks.md             # Phase 2 output (/speckit-tasks command - NOT created by /speckit-plan)
```

### Source Code (repository root)

```text
android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/
├── ObsiWidget.kt                  # Today widget: add metadata rendering (chips/date/priority), transparency support [MODIFY]
├── ObsiWidgetReceiver.kt          # Today widget's GlanceAppWidgetReceiver [unchanged]
├── TaskWrapper.kt                 # Native task model mirroring Dart Task; add scheduled-date write helper [MODIFY]
├── TaskCheckActionCallback.kt     # Existing tap-to-complete callback [unchanged]
├── AddTaskActionCallback.kt       # Existing add-task callback [unchanged]
├── OpenTaskActionCallback.kt      # Existing open-in-app callback [unchanged]
├── WidgetConfigureActivity.kt     # Existing (largely dead) theme config screen [unchanged, or extended for transparency toggle]
├── MoveToTodayActionCallback.kt   # NEW: sets a task's scheduled date to today, background vault write
├── InboxWidget.kt                 # NEW: GlanceAppWidget for the Inbox widget, reusing shared row composables from ObsiWidget.kt
└── InboxWidgetReceiver.kt         # NEW: GlanceAppWidgetReceiver for the Inbox widget

android/app/src/main/res/xml/
├── obsiditasks_widget_provider.xml   # Existing Today widget provider info [unchanged]
└── inbox_widget_provider.xml         # NEW: Inbox widget provider info (mirrors the Today one)

android/app/src/main/AndroidManifest.xml   # [MODIFY] register the new InboxWidgetReceiver + provider, same pattern as the existing Today/Notes widget receivers

lib/src/core/
├── system_widget.dart             # [MODIFY] add an Inbox-scoped task fetch + a second saveWidgetData/updateWidget call targeting the new Inbox widget receiver
└── tasks/task_manager.dart        # [MODIFY, maybe] add a named `getInboxTasks()` convenience wrapper around the existing `filterTasks(date, true)`, mirroring `getTodayTasks()`

lib/src/core/background/vault_monitor_service.dart      # [MODIFY] also push Inbox task updates on vault change, alongside the existing Today push
lib/src/screens/inbox_tasks/cubit/inbox_tasks_cubit.dart # [MODIFY] also push Inbox task updates after in-app Inbox edits, alongside the existing Today push
```

**Structure Decision**: This feature stays entirely within the existing single-app structure — no new project, module, or package. Native widget work is added under the existing `TasksWidget/` Kotlin package (new files follow the existing one-`GlanceAppWidget`-plus-one-`Receiver`-plus-one-provider-XML pattern already used for the Today and Notes widgets), and the Dart-side bridge is extended in the existing `system_widget.dart` rather than introducing a new file or abstraction, per Constitution Principle V.

## Complexity Tracking

*No Constitution Check violations requiring justification — this section is intentionally empty.*
