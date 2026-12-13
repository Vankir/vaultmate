# Contract: Widget Row Actions (Glance `ActionCallback`s)

The interface a widget row exposes to the user: each interactive element is bound to an `ActionCallback` with a fixed set of `ActionParameters`. This documents the existing callbacks (unchanged, for reference/compatibility) and the one new callback this feature adds.

## Existing (unchanged by this feature)

| Callback | Trigger | Parameters | Effect |
|---|---|---|---|
| `TaskCheckActionCallback` | Tap checkbox | `taskJson: String` (full `TaskWrapper` JSON), `newStatus: Boolean` | Writes new status to the vault file at `filePath`/`fileOffset` (background), updates Glance state, refreshes the widget. Applies to both Today and Inbox widgets after this feature (FR-009). |
| `OpenTaskActionCallback` | Tap task title/text | `taskJson: String` | Opens the app to that task. Unchanged. |
| `AddTaskActionCallback` | Tap the header "+" icon | *(none)* | Opens the app's add-task flow. Unchanged. |

## New: `MoveToTodayActionCallback` (Inbox widget only)

| | |
|---|---|
| Trigger | A new per-row quick-action affordance on the **Inbox widget only** (e.g. an icon button, structurally parallel to the checkbox) |
| Parameters | `taskJson: String` — full `TaskWrapper` JSON for the tapped task (same convention as `TaskCheckActionCallback`) |
| Vault write | Locate the task's line via `filePath`/`fileOffset` (same lookup as `updateTaskStatusInFile`); set/replace its `⏳ YYYY-MM-DD` scheduled-date marker (see `markdown_task_markers.dart`) to today's date. If no `⏳` marker exists on the line yet, insert one following the same placement convention the Dart serializer uses for a newly-scheduled task. Uses the same "find line at offset, regex-edit, rewrite file" approach as the existing status writer — no new file-access mechanism. |
| On success | Update Glance state to drop the task from the Inbox widget's cached list; call `.update()` on the Inbox widget. Additionally trigger a Today widget refresh (e.g. broadcast/update call to `ObsiWidgetReceiver`) so the task appears there without waiting for the next vault-change-triggered push (FR-013). |
| On failure | Leave the task in the Inbox widget's cached list untouched; no partial/optimistic removal (FR-012). |
| Return value convention | Boolean success/failure, mirroring `updateTaskStatusInFile(done: Boolean): Boolean`'s existing convention. |

## Row-level contract (both widgets, after this feature)

Each rendered task row additionally carries (read-only, no new callback needed):

- Zero or more tag chips, rendered from `TaskWrapper.tags` (no interaction).
- A compact date + icon, rendered from `TaskWrapper.due`/`scheduled` computed against the current device date (no interaction).
- A priority indicator, rendered from `TaskWrapper.priority` when `high`/`highest` (no interaction).

These are presentation-only additions to the existing row composable and introduce no new `ActionParameters`.
