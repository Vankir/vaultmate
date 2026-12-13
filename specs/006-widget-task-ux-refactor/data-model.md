# Phase 1 Data Model: Widget UX Refactor

No database or new persistent entity is introduced. This document describes the shape of the existing data this feature reads, extends the rendering of, or mutates — the vault-backed `Task`, the widget's cached JSON payload, and per-widget configuration.

## Task (existing — `lib/src/core/tasks/task.dart` / `TaskWrapper.kt`)

The single vault to-do item. This feature adds no new fields; it changes which already-existing fields the widget renders and, for one field, how it can be mutated from the widget.

| Field | Type | Notes for this feature |
|---|---|---|
| `description` | String | Rendered as the task title today; unchanged. |
| `tags` | List\<String\> | **New**: rendered as chips on both widgets (FR-001). Already fully populated on `TaskWrapper` today, just unused by the row UI. |
| `status` | enum: `todo`, `inprogress`, `done`, `cancelled` | Drives the existing checkbox/tap-to-complete flow; unchanged by this feature. |
| `priority` | enum: `lowest`, `low`, `normal`, `medium`, `high`, `highest` | **New**: `high`/`highest` render a distinct indicator (FR-003); other levels render nothing, by design (see spec Assumptions). |
| `due` | ISO 8601 date string, nullable | **New**: rendered as a compact date + icon when set (FR-002), computed live at render time (see research.md §3), alongside `scheduled`. |
| `scheduled` | ISO 8601 date string, nullable | **New**: same rendering as `due`. **New mutation path**: the Inbox widget's "move to Today" action (FR-010–FR-013) sets this field to today's date via an in-place markdown edit — see the write contract below. |
| `filePath`, `fileOffset` | String | Already used to locate the task's line in its vault file for the existing status-toggle write; reused unchanged for the new scheduled-date write. |
| `recurrenceRule`, `created`, `done`, `cancelled` (date), `start` | — | Not read or written by this feature. |

Markdown marker reference (`lib/src/core/tasks/markdown_task_markers.dart`, source of truth for round-trip compatibility per Constitution Principle II):

- Scheduled date marker: `⏳` followed by `YYYY-MM-DD` — this is exactly what the new native "move to today" write must produce/update, so the existing Dart parser reads it back correctly.
- Priority markers (emoji): `⏬` lowest, `🔽` low, *(none)* normal, `🔼` medium, `⏫` high, `🔺` highest. Only `high`/`highest` map to a widget indicator per this feature's scope; the underlying markers for all levels are unaffected.
- Status markers: `[ ]` todo, `[/]` inprogress, `[x]` done, `[-]` cancelled — unchanged, already handled by the existing status-toggle writer.

## Today/Inbox categorization (existing — `TaskManager.filterTasks`)

Not a stored field — a derived view. `TaskManager.getTodayTasks()` (existing) wraps `filterTasks(DateTime.now(), false)`; the in-app Inbox screen already calls `filterTasks(DateTime.now(), true)` for the inverse. This feature reuses that same derivation (see research.md §2 for the proposed `getInboxTasks()` naming) — a task moved to "scheduled = today" naturally stops matching the Inbox filter and starts matching the Today filter on the next query, with no new categorization logic.

## Widget Task Payload (existing shape, two instances after this feature)

The JSON array pushed from Dart to native via `home_widget`, one `Task.toJsonMap()` per task:

```json
{
  "description": "string",
  "tags": ["string", "..."],
  "status": "todo | inprogress | done | cancelled",
  "priority": "lowest | low | normal | medium | high | highest",
  "created": "ISO-8601 | null",
  "done": "ISO-8601 | null",
  "cancelled": "ISO-8601 | null",
  "due": "ISO-8601 | null",
  "start": "ISO-8601 | null",
  "scheduled": "ISO-8601 | null",
  "recurrenceRule": "string | null",
  "filePath": "string | null",
  "fileOffset": "string | null"
}
```

Today: one such array under `home_widget` key `"tasks"`, consumed by `ObsiWidgetReceiver`. **New**: a second, independent array of the same shape under a new key (e.g. `"inbox_tasks"`), consumed by the new `InboxWidgetReceiver`, populated from the Inbox-filtered task list instead of Today's.

## Widget Configuration (existing — `WidgetConfigureActivity`, per-`appWidgetId` SharedPreferences)

| Setting | Status | Notes |
|---|---|---|
| Theme (`light`/`black`) | Existing, currently dead | Stored per-widget but ignored by the actual color-resolution functions, which always use `GlanceTheme.colors` (system theme). Out of scope to fix. |
| Background opacity | **New** | Per-widget setting (default ~80% when transparency is enabled), read the same way the theme preference already is, applied as an alpha value on the existing `GlanceModifier.background(...)` call (FR-006). Independent per widget instance (Today and Inbox can differ). |

## State transition: Inbox → Today (via "move to Today")

```
[Task, scheduled = null or non-today, matches Inbox filter]
        │  user triggers "move to Today" quick action (Inbox widget row)
        ▼
[Native: MoveToTodayActionCallback writes "⏳ <today>" into the task's markdown line, in background]
        │
        ├─ success → task now has scheduled = today
        │        → next Inbox widget refresh: task excluded (no longer matches Inbox filter)
        │        → next Today widget refresh: task included (matches Today filter)
        │
        └─ failure (file write fails) → task's stored data unchanged
                 → task remains visible on the Inbox widget (FR-012)
```
