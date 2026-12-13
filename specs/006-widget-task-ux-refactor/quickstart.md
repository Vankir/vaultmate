# Quickstart: Validating the Widget UX Refactor

Manual, on-device validation guide. There is no existing Kotlin unit-test harness for the native widget code (consistent with current project practice — see `plan.md` Constitution Check), so the primary verification for the native/UI parts of this feature is on-device, against a real vault. Any new Dart-side logic (e.g. `TaskManager.getInboxTasks()`) should additionally be covered by `flutter test` per Constitution Principle III — run `flutter test` as usual before validating on-device.

## Prerequisites

- A physical device or emulator with the app installed, pointed at a real (or test) Obsidian vault directory, per the app's existing vault-setup flow.
- In that vault, create a small set of tasks covering the metadata combinations this feature renders:
  1. A task with tags, a due date within a week, and Normal priority.
  2. A task with no tags, no dates, and Normal priority (baseline/empty case).
  3. A task with High or Highest priority and no other metadata.
  4. A task with a `scheduled` date of today (should appear on Today).
  5. A task with no date at all (should appear on Inbox).
  6. A task with several tags (5+) to check chip truncation/scroll.

## US1 — Task metadata on the widget

1. Add the existing Today widget to the home screen (or use one already placed).
2. Confirm task #1 shows its tags as chips and a compact due-date label with an icon.
3. Confirm task #3 shows a distinct priority indicator (color/icon).
4. Confirm task #2 shows only its title and checkbox — no empty chip/icon placeholders.
5. Confirm task #6's tag chips truncate or scroll rather than overflowing the row.
→ Matches spec Acceptance Scenarios for User Story 1; validates FR-001–FR-004.

## US2 — Dedicated Inbox widget

1. Add the new Inbox widget to the home screen, alongside the existing Today widget.
2. Confirm the Inbox widget lists task #5 (no date) and not task #4 (scheduled today).
3. Confirm the Today widget still lists task #4 and not task #5.
4. Tap a checkbox and a task title on the Inbox widget; confirm the same tap-to-complete and open-in-app behavior as the Today widget (existing behavior, should carry over unchanged).
→ Matches User Story 2; validates FR-007–FR-009.

## US3 — Move an Inbox task to Today

1. On the Inbox widget, trigger the new "move to today" action on task #5.
2. Without opening the app, wait a moment, then re-open the vault file for task #5 in a text editor (or via Obsidian) and confirm it now contains a `⏳ <today's date>` marker.
3. Refresh/re-open the Today widget (or wait for its next scheduled refresh) and confirm task #5 now appears there.
4. Refresh/re-open the Inbox widget and confirm task #5 no longer appears there.
5. Repeat with the device offline or with the vault storage temporarily inaccessible (e.g. revoke storage permission) to confirm the task stays on the Inbox widget rather than disappearing (FR-012).
→ Matches User Story 3; validates FR-010–FR-013 and the data-model's Inbox→Today state transition.

## US4 — Background transparency

1. Open the widget's configuration (long-press → widget settings, or however `WidgetConfigureActivity` is invoked) and enable the semi-transparent background option.
2. Confirm the widget background becomes translucent (~80% opacity) and the home screen wallpaper is partly visible behind it.
3. Switch the device between Light and Dark system theme; confirm the widget's colors already follow correctly (regression check — this was already implemented before this feature; it should be unaffected by the transparency change).
→ Matches User Story 4; validates FR-005 (regression) and FR-006 (new).

## Cross-cutting checks

- With both widgets on the home screen simultaneously, confirm interacting with one (completing a task, moving a task) never causes the other to show stale or incorrect data after its own next refresh.
- Resize each widget to its smallest supported size and confirm secondary metadata (tags, date, priority) hides gracefully, keeping title + checkbox legible (per spec Edge Cases).
