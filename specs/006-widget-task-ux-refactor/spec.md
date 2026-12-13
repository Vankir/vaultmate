# Feature Specification: Widget UX Refactor

**Feature Branch**: `006-widget-task-ux-refactor`

**Created**: 2026-09-19

**Status**: Draft

**Input**: User description: "Refactor the Android home screen widgets to improve UX and information density: task metadata (tags, dates, priority) display, dark/light theming with background transparency, and a new dedicated Inbox widget alongside the existing Today widget." (Note: the original request also proposed Task Detail screen changes — human-readable date placeholders, priority color coding, tag auto-suggest — which were explicitly descoped to keep this spec focused on the widget only. The original "quick filter tabs" idea was replaced with a second, separate Inbox widget, since the existing widget already only ever shows Today's tasks. Tap-to-complete with background vault sync was also descoped after confirming it is already implemented in the current app.)

## User Scenarios & Testing *(mandatory)*

### User Story 1 - See task metadata at a glance on the widget (Priority: P1)

A user glances at their home screen widget and wants to know, without opening the app, which tasks have tags, when they're due or scheduled, and how urgent they are.

**Why this priority**: This is the core value of a home screen widget — surfacing enough information that opening the app becomes unnecessary for routine checks. Today the widget shows only a checkbox and title, hiding data the app already has.

**Independent Test**: Add tags, a due/scheduled date, and a High priority to a task in the app; confirm the widget row shows tag chips, a compact date with icon, and a priority indicator without opening the app.

**Acceptance Scenarios**:

1. **Given** a task has one or more tags, **When** it appears in the widget list, **Then** its tags render as small styled chips near the task title.
2. **Given** a task has a due or scheduled date, **When** it appears in the widget list, **Then** the date shows in compact form (e.g., "Today", "19 Sep") next to a calendar/clock icon.
3. **Given** a task is High or Highest priority, **When** it appears in the widget list, **Then** a distinct color/icon indicator marks it as urgent.
4. **Given** a task has no tags, no date, and Normal/Low/Lowest priority, **When** it appears in the widget list, **Then** only the title and checkbox show, with no empty chip/icon placeholders.

---

### User Story 2 - Add a dedicated Inbox widget (Priority: P2)

A user wants a second home-screen widget that always shows their Inbox tasks, separate from the existing widget that shows Today's tasks, so they can place both side by side and check either context at a glance.

**Why this priority**: Extends the widget's usefulness to a second task context without added interaction complexity (no in-widget switching needed); secondary to improving the existing widget's metadata display.

**Current behavior note**: The existing widget already shows only Today's tasks (it always calls the app's "today tasks" query) — that scope stays unchanged. This story adds a new, independent widget the user can place on their home screen that shows Inbox tasks instead, sharing the same metadata display and theming behavior as the Today widget (tap-to-complete is existing, unchanged behavior on both).

**Independent Test**: Add the new Inbox widget to the home screen; confirm it lists only Inbox tasks. Confirm the existing Today widget, placed alongside it, continues to show only Today's tasks.

**Acceptance Scenarios**:

1. **Given** the user adds the new Inbox widget to their home screen, **When** it renders, **Then** it shows only Inbox tasks.
2. **Given** the existing Today widget is also on the home screen, **When** either widget renders, **Then** each shows only its own list (Today or Inbox) and neither affects the other.
3. **Given** the Inbox widget is showing tasks, **When** the user taps a checkbox or views a task's metadata on it, **Then** it behaves the same way as the Today widget (same chips, date, priority, and theming behavior), just scoped to Inbox tasks.

---

### User Story 3 - Quickly move an Inbox task to Today (Priority: P2)

A user browsing their Inbox widget sees a task they want to tackle today and wants to move it there in one tap, without opening the app.

**Why this priority**: This is the main reason to put an Inbox list on a widget at all — triaging into Today is the core Inbox workflow; without it, the Inbox widget is read-only and less useful.

**Current behavior note**: The in-app Inbox screen already has this exact capability as a swipe gesture ("swipe left to schedule for today"), which sets the task's scheduled date to today and this in turn makes it match the Today list. This story brings that same action to the Inbox widget as a per-row quick action, since widgets don't support swipe gestures the same way.

**Independent Test**: On the Inbox widget, trigger the "move to today" action on a task; confirm the task's vault file is updated with today's scheduled date in the background without opening the app, and confirm the task subsequently appears on the Today widget and no longer as an Inbox-only task.

**Acceptance Scenarios**:

1. **Given** a task on the Inbox widget, **When** the user triggers its "move to today" action, **Then** the task's scheduled date is set to today in its vault markdown file, in the background, without opening the app.
2. **Given** a task was just moved to today, **When** the Today widget next refreshes, **Then** that task appears in the Today widget's list.
3. **Given** a task was just moved to today, **When** the Inbox widget next refreshes, **Then** that task no longer appears in the Inbox widget's list (it now matches Today instead).

---

### User Story 4 - Widget blends with the user's wallpaper (Priority: P3)

A user with a distinctive wallpaper wants the widget background to blend in rather than showing a solid block of color.

**Why this priority**: Purely visual polish; desirable but does not change what information or actions are available.

**Current behavior note**: Dark/Light theme matching is already implemented — the widget reads its background and text colors from Glance's default day/night color providers (`GlanceTheme.colors`), which already follow the system theme automatically. (A separate manual light/black theme selector still exists in the widget's configuration screen, but it's dead code — the color functions ignore it and always use the system-theme colors instead.) What's missing is background transparency: the widget currently renders a fully solid background with no opacity control at all.

**Independent Test**: Switch the device between light and dark system themes and confirm the widget's colors already follow (regression check, not new behavior); enable the new transparency option and confirm the wallpaper shows through the widget background.

**Acceptance Scenarios**:

1. **Given** the device is in Dark mode, **When** the widget renders, **Then** it uses a dark color scheme; switching to Light mode uses a light scheme (existing behavior to preserve, not new work).
2. **Given** the user enables a semi-transparent background, **When** the widget renders, **Then** its container background is translucent (default ~80% opacity) so the wallpaper is partially visible behind it.

---

### Edge Cases

- A task has no tags, no due/scheduled date, and Normal/Low/Lowest priority: the widget shows only title and checkbox, with no empty chips or icons taking up space.
- A task has many tags: the widget's chip row truncates or scrolls rather than pushing other rows out of view.
- The widget is resized very small by the user: secondary metadata (tags, date, priority) is hidden first, keeping only title and checkbox, rather than clipping content unreadably.
- The "move to today" action's background file update fails (file moved, permissions revoked): the task stays visible on the Inbox widget and is not falsely shown as moved, consistent with the vault file remaining the source of truth.
- A task on the Inbox widget already has a due date in the future (but no scheduled date): triggering "move to today" still sets today as its scheduled date, which is what makes it match the Today list, without altering its existing due date.

## Requirements *(mandatory)*

### Functional Requirements

**Metadata & density**
- **FR-001**: The widget MUST render a task's tags as visually distinct chips near its title when the task has tags.
- **FR-002**: The widget MUST render a task's due or scheduled date in compact form (e.g., "Today", "19 Sep") with an accompanying calendar/clock icon when a date is set.
- **FR-003**: The widget MUST render a distinct color/icon indicator for tasks with High or Highest priority; tasks with Normal, Low, or Lowest priority show no indicator.
- **FR-004**: The widget MUST omit metadata chips/icons entirely for a task that has none of tags, date, or high-tier priority, rather than showing empty placeholders.

**Theming**
- **FR-005**: The widget MUST continue to render using a color scheme matching the device's current system theme (Light/Dark) — already implemented via Glance's default day/night color providers; this feature must not regress it.
- **FR-006**: The widget MUST support an optional semi-transparent background (default ~80% opacity) as a user-configurable widget setting — new work, since the widget currently renders a fully solid background with no opacity control.

**Dedicated Inbox widget**
- **FR-007**: The app MUST offer a second, independent home-screen widget that displays only Inbox tasks, addable to the home screen separately from the existing Today widget.
- **FR-008**: The existing Today widget MUST continue to show only Today's tasks, unaffected by the addition of the Inbox widget.
- **FR-009**: The Inbox widget MUST apply the same metadata display (FR-001–FR-004) and theming (FR-005–FR-006) as the Today widget; existing tap-to-complete behavior (already implemented) carries over unchanged to the Inbox widget.

**Quick move to Today (Inbox widget)**
- **FR-010**: Each task row on the Inbox widget MUST offer a quick action to move that task to Today, mirroring the app's existing in-app "swipe to schedule for today" behavior.
- **FR-011**: Triggering the move-to-today action MUST set the task's scheduled date to today in its vault markdown file, in the background, without requiring the app to be opened or brought to the foreground.
- **FR-012**: If the background file update for a move-to-today action fails or cannot be confirmed, the task MUST remain visible on the Inbox widget rather than being falsely removed.
- **FR-013**: After a task is successfully moved to today, it MUST appear on the Today widget and MUST NOT appear on the Inbox widget on their next respective refreshes.

### Key Entities

- **Task**: A single vault to-do item; relevant attributes for this feature are its title, tags, priority level (one of six ordered levels), due date, scheduled date, and completion status. All of this data already exists on the task and is not being added — this feature only changes how it is surfaced and acted on from the widget.
- **Widget (Today / Inbox)**: A home-screen widget instance bound to one predefined task list. The existing widget is bound to Today; this feature adds a second, independently placeable widget bound to Inbox. Both share the same rendering and interaction behavior.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A user can identify a task's tags, due/scheduled date, and priority directly from the widget, without opening the app, for any task that has that metadata.
- **SC-002**: A user can place a dedicated Inbox widget on their home screen alongside the existing Today widget, and each reliably shows only its own task list.
- **SC-003**: The widget's background remains legible and visually coherent whether opaque or set to the new semi-transparent option, over both light and dark wallpapers.
- **SC-004**: A user can move a task from Inbox to Today in a single tap on the Inbox widget, without opening the app, and see it reflected on the Today widget shortly after.

## Assumptions

- This feature targets the Android home screen widget only. No iOS home-screen widget currently exists in the app (only the cross-platform plugin dependency is present, with no native iOS widget extension implemented), so there is no iOS counterpart to keep in parity with yet; iOS widget support remains a separate, future effort.
- Task Detail screen changes (date placeholders, priority color coding, tag auto-suggest) from the original request are explicitly out of scope for this spec and may be captured in a separate feature if pursued later.
- "Compact date format" follows common relative/short conventions already familiar to users (e.g., "Today", "Tomorrow", short "19 Sep" for other dates).
- Priority visual indicators are shown only for the two highest tiers (High, Highest) to keep the widget uncluttered; Normal/Low/Lowest priority tasks are visually indistinguishable from each other on the widget.
- Tap-to-complete (background vault-file sync without opening the app) is already implemented today and is explicitly out of scope for this spec — no changes to that behavior are proposed here.
- Dark/Light theme matching is already implemented today via Glance's default color providers and is out of scope as new work — this feature only adds the background transparency option on top of it. The existing unused manual light/black theme selector in the widget configuration screen is not addressed by this spec.
- The existing widget's task source (`getTodayTasks()`) stays unchanged; the Inbox widget is a new, separate widget bound to the app's existing Inbox task list, not a modification of the Today widget's data source.
- "Move to today" sets the task's scheduled date to today, matching the exact effect of the existing in-app Inbox swipe-to-schedule-for-today gesture; it does not touch the task's due date. A task's Today/Inbox categorization is derived from its dates by the existing task-filtering logic, so no new categorization concept is introduced.
