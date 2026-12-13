---

description: "Task list for Widget UX Refactor implementation"
---

# Tasks: Widget UX Refactor

**Input**: Design documents from `/specs/006-widget-task-ux-refactor/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md (all present)

**Tests**: Not broadly requested for this feature (native widget code has no existing Kotlin test harness — validated manually via quickstart.md, per plan.md's Constitution Check). One test task is included for the single piece of *new* `lib/src/core` logic this feature adds, per Constitution Principle III (NON-NEGOTIABLE).

**Organization**: Tasks are grouped by user story (from spec.md, in priority order) to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (US1–US4)
- Tasks touching the same file are never marked `[P]`, even if logically independent, to avoid edit conflicts

## Path Conventions

Single Flutter app with a native Android platform surface — no separate frontend/backend. Native widget code lives under `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/`; Dart bridge code lives under `lib/src/core/`.

---

## Phase 1: Setup

**Purpose**: Confirm a clean baseline before touching widget code.

- [X] T001 Confirm a clean baseline: run `flutter test` and a debug Android build (`flutter build apk --debug`, or `./gradlew :app:assembleDebug` from `android/`) from the repository root and confirm both succeed before making any changes.

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: The one piece of shared infrastructure multiple stories build on: making the Today widget's row-rendering and background/theme helpers reusable so the new Inbox widget (US2) can call them without duplication, and so the transparency change (US4) applies to both widgets automatically (per research.md §1).

**⚠️ CRITICAL**: Complete before starting User Story 2, User Story 3, or User Story 4. User Story 1 can start immediately after this, since it fills in the functions this task exposes.

- [X] T002 In `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/ObsiWidget.kt`, change `RowWithCheckbox`, `getWidgetBackgroundColor`, and `getFontColor` from `private` to internal top-level composables/functions (no behavior change — the Today widget must render identically after this refactor) so a future `InboxWidget.kt` can call them directly.

**Checkpoint**: Foundation ready — User Story 1 can now begin; User Stories 2–4 remain blocked until US1 lands the real logic inside these shared functions.

---

## Phase 3: User Story 1 - See task metadata at a glance on the widget (Priority: P1) 🎯 MVP

**Goal**: The Today widget renders tag chips, a compact due/scheduled date with icon, and a High/Highest priority indicator per row, omitting all of these cleanly when a task has none (FR-001–FR-004).

**Independent Test**: Add tags, a due/scheduled date, and a High priority to a task in the app; confirm the Today widget row shows tag chips, a compact date with icon, and a priority indicator without opening the app.

### Implementation for User Story 1

- [X] T003 [US1] In `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/ObsiWidget.kt`, add a tag-chip row composable that renders `TaskWrapper.tags` as small styled chips, called from `RowWithCheckbox` only when `tags.isNotEmpty()` (FR-001).
- [X] T004 [US1] In the same file, add a compact date + icon composable/helper that computes "Today" / "Tomorrow" / short `"19 Sep"`-style labels from `TaskWrapper.due`/`scheduled`, comparing against the current device date at render time (per research.md §3, to avoid stale labels), called from `RowWithCheckbox` only when a due or scheduled date is set (FR-002).
- [X] T005 [US1] In the same file, add a priority-indicator composable that renders a distinct color/icon only when `TaskWrapper.priority` is `high` or `highest`; render nothing for `normal`/`low`/`lowest` (FR-003, per spec Assumptions).
- [X] T006 [US1] Wire T003–T005 into `RowWithCheckbox` so a task with no tags, no date, and non-high priority renders only its title and checkbox, with no empty chip/icon placeholders (FR-004).
- [X] T007 [US1] In the same file, add chip-row truncation/scrolling for tasks with many tags, and confirm (adjusting layout as needed) that at very small widget sizes secondary metadata (tags, date, priority) hides before title/checkbox does (spec Edge Cases).

**Checkpoint**: Today widget's metadata display is fully functional and independently testable. This is the MVP.

---

## Phase 4: User Story 2 - Add a dedicated Inbox widget (Priority: P2)

**Goal**: A second, independent home-screen widget shows only Inbox tasks, sharing the Today widget's metadata rendering and existing tap-to-complete behavior (FR-007–FR-009).

**Independent Test**: Add the new Inbox widget to the home screen; confirm it lists only Inbox tasks. Confirm the existing Today widget, placed alongside it, continues to show only Today's tasks.

**Depends on**: Foundational (T002) and User Story 1 (T003–T006, so the Inbox widget has real metadata rendering to reuse, not empty stubs).

### Implementation for User Story 2

- [X] T008 [P] [US2] Create `android/app/src/main/res/xml/inbox_widget_provider.xml`, mirroring the existing `obsiditasks_widget_provider.xml` (`AppWidgetProviderInfo`).
- [X] T009 [P] [US2] Add `TaskManager.getInboxTasks()` to `lib/src/core/tasks/task_manager.dart`, wrapping `filterTasks(DateTime.now(), true)`, mirroring the existing `getTodayTasks()` wrapper.
- [X] T010 [P] [US2] Create `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/InboxWidgetReceiver.kt` (a `GlanceAppWidgetReceiver`), mirroring `ObsiWidgetReceiver.kt`.
- [X] T011 [US2] Create `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/InboxWidget.kt` (a `GlanceAppWidget`), reusing the shared composables from `ObsiWidget.kt` (T002–T006) and reading its task list from a new, Inbox-specific Glance state key (depends on T002, T003–T006, T010).
- [X] T012 [US2] Register `InboxWidgetReceiver` and `inbox_widget_provider.xml` in `android/app/src/main/AndroidManifest.xml`, mirroring the existing Today widget's `<receiver>` entry (depends on T008, T010).
- [X] T013 [US2] Extend `lib/src/core/system_widget.dart`'s `HomeWidgetHandler`: add an Inbox-scoped fetch using `TaskManager.getInboxTasks()` (T009) and push it via `HomeWidget.saveWidgetData`/`updateWidget(name: 'InboxWidgetReceiver')` under a new key, per `contracts/widget-data-payload.md` (depends on T009).
- [X] T014 [P] [US2] Wire the new Inbox push (T013) into `lib/src/core/background/vault_monitor_service.dart`, alongside the existing Today push (depends on T013).
- [X] T015 [P] [US2] Wire the new Inbox push (T013) into `lib/src/screens/inbox_tasks/cubit/inbox_tasks_cubit.dart`, alongside the existing Today push (depends on T013).
- [X] T016 [P] [US2] Add `flutter test` coverage for `TaskManager.getInboxTasks()` in `test/` (Constitution Principle III — new `lib/src/core` logic must be tested) (depends on T009).

**Checkpoint**: Both Today and Inbox widgets are independently placeable and each shows only its own list. User Stories 1 and 2 both work independently.

---

## Phase 5: User Story 3 - Quickly move an Inbox task to Today (Priority: P2)

**Goal**: A one-tap action on an Inbox widget row sets the task's scheduled date to today via a background vault-file write, so it moves to the Today list without opening the app (FR-010–FR-013).

**Independent Test**: On the Inbox widget, trigger the "move to today" action on a task; confirm the task's vault file is updated with today's scheduled date in the background without opening the app, and confirm the task subsequently appears on the Today widget and no longer as an Inbox-only task.

**Depends on**: User Story 2 (T010–T012; the Inbox widget must exist before an action can be added to its rows).

### Implementation for User Story 3

- [X] T017 [US3] In `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/TaskWrapper.kt`, add a scheduled-date write method (mirroring `updateTaskStatusInFile`'s find-line-at-offset-and-regex-edit approach) that sets/replaces the `⏳ YYYY-MM-DD` marker to today's date, per `data-model.md`'s markdown marker reference.
- [X] T018 [US3] Create `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/MoveToTodayActionCallback.kt` (an `ActionCallback`), calling T017's method in the background, then updating Glance state to drop the task from the Inbox widget's list and triggering a Today widget refresh on success; on failure, leaving the task visible on the Inbox widget (FR-012), per `contracts/widget-actions.md` (depends on T017).
- [X] T019 [US3] In `InboxWidget.kt`, add the "move to today" quick-action affordance (an icon button) to each row, wired to `MoveToTodayActionCallback` (T018) (depends on T011, T018).

**Checkpoint**: Users can triage Inbox tasks into Today directly from the widget. User Stories 1–3 all work independently and together.

---

## Phase 6: User Story 4 - Widget blends with the user's wallpaper (Priority: P3)

**Goal**: An optional semi-transparent background (default ~80% opacity) is available per widget, without regressing the already-implemented Dark/Light theme matching (FR-005 regression check, FR-006 new work).

**Independent Test**: Switch the device between light and dark system themes and confirm the widget's colors already follow (regression check, not new behavior); enable the new transparency option and confirm the wallpaper shows through the widget background.

**Depends on**: Foundational (T002; applies the change to the now-shared `getWidgetBackgroundColor`, so it automatically covers both Today and Inbox widgets).

### Implementation for User Story 4

- [X] T020 [US4] Add a per-`appWidgetId` background-opacity setting to `android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/WidgetConfigureActivity.kt` (alongside, not replacing, the existing dead theme selector) and a corresponding control in `android/app/src/main/res/layout/widget_configure_activity.xml`.
- [X] T021 [US4] Apply the stored opacity value as an alpha channel on the `ColorProvider` returned by the shared `getWidgetBackgroundColor()` (T002) in `ObsiWidget.kt`, so both the Today and Inbox widgets respect it (depends on T002, T020).

**Checkpoint**: All four user stories are independently functional.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Final validation across all stories.

- [X] T022 [P] Run the full `flutter test` suite to confirm no regressions from the Dart-side changes (`task_manager.dart`, `system_widget.dart`, `vault_monitor_service.dart`, `inbox_tasks_cubit.dart`).
- [ ] T023 Execute `quickstart.md` end-to-end on a physical device or emulator against a real vault: all four user stories, the Dark/Light regression check (FR-005), and the cross-cutting checks (both widgets on the home screen simultaneously; small-size resize degradation).

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies.
- **Foundational (Phase 2)**: Depends on Setup. Blocks User Stories 2 and 4 directly; User Story 1 can start right after (it implements the logic inside the functions T002 exposes).
- **User Story 1 (Phase 3)**: Depends on Foundational (T002) only.
- **User Story 2 (Phase 4)**: Depends on Foundational (T002) **and** User Story 1 (T003–T006) — the Inbox widget reuses US1's real metadata-rendering logic, not a stub.
- **User Story 3 (Phase 5)**: Depends on User Story 2 (T010–T012) — the Inbox widget must exist before its rows can carry a new action.
- **User Story 4 (Phase 6)**: Depends on Foundational (T002) only — independent of US2/US3, though it visually applies to whichever widgets exist.
- **Polish (Phase 7)**: Depends on all four user stories being complete.

### Notes on independence

Per spec.md, User Stories 1–4 are each independently *testable and demoable* once built — this task list's inter-story dependencies (US2 → US1, US3 → US2) reflect genuine build-order requirements (you can't share logic that doesn't exist yet, and you can't add a row action to a widget that doesn't exist yet), not incidental coupling. Once built in this order, each story's Independent Test in spec.md can be run in isolation.

### Parallel Opportunities

- Within User Story 2: T008, T009, T010 touch three different files with no dependency between them — can run in parallel. T014, T015, T016 similarly touch three different files after T013 completes — can run in parallel.
- User Story 4 (T020–T021) can be developed in parallel with User Story 2/3 by a different person, since it only depends on Foundational (T002), not on US2/US3 — just expect a merge in `ObsiWidget.kt` alongside US2's `InboxWidget.kt` work.
- T022 (full test run) can start as soon as all Dart-side tasks (T009, T013, T014, T015, T016) are done, in parallel with any remaining native-only work.

---

## Parallel Example: User Story 2

```bash
# After Foundational (T002) and User Story 1 (T003-T006) are done:
Task: "Create android/app/src/main/res/xml/inbox_widget_provider.xml"
Task: "Add TaskManager.getInboxTasks() in lib/src/core/tasks/task_manager.dart"
Task: "Create android/app/src/main/kotlin/com/scanworks/obsi/TasksWidget/InboxWidgetReceiver.kt"

# After T013 (system_widget.dart Inbox push) is done:
Task: "Wire Inbox push into lib/src/core/background/vault_monitor_service.dart"
Task: "Wire Inbox push into lib/src/screens/inbox_tasks/cubit/inbox_tasks_cubit.dart"
Task: "Add flutter test coverage for TaskManager.getInboxTasks()"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Setup (T001).
2. Complete Phase 2: Foundational (T002).
3. Complete Phase 3: User Story 1 (T003–T007).
4. **STOP and VALIDATE**: Run the User Story 1 section of `quickstart.md` independently.
5. Ship the enhanced Today widget as the MVP; Inbox widget and transparency can follow in later releases.

### Incremental Delivery

1. Setup + Foundational → foundation ready.
2. User Story 1 → validate → ship (Today widget metadata — MVP).
3. User Story 2 → validate → ship (dedicated Inbox widget).
4. User Story 3 → validate → ship (move-to-today quick action).
5. User Story 4 → validate → ship (background transparency).

Each story adds value without breaking the previous ones, matching spec.md's priority order (P1 → P2 → P2 → P3).

---

## Notes

- `[P]` tasks touch different files with no dependency between them.
- `[Story]` label maps each task to its spec.md user story for traceability.
- No task in this feature requires a new third-party dependency (Constitution Principle V) or touches iOS code (Android-only scope, per plan.md's Constitution Check).
- Native Kotlin widget code has no existing unit-test harness in this repo; verification for those tasks is the on-device `quickstart.md` run (T023), not an automated test task.
