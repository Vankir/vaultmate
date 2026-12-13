# Contract: Dart → Native Widget Data Payload

This is the interface between the Flutter app (`lib/src/core/system_widget.dart`) and the native Android widgets, carried by the `home_widget` plugin's key/value + broadcast mechanism. It is an existing contract for the Today widget; this feature adds a second instance of the same shape for the Inbox widget.

## Channel: `home_widget` saved preference + update broadcast

| | Today (existing) | Inbox (new) |
|---|---|---|
| `HomeWidget.saveWidgetData<String>` key | `"tasks"` | `"inbox_tasks"` |
| `HomeWidget.updateWidget(name: ...)` target | `"ObsiWidgetReceiver"` | `"InboxWidgetReceiver"` |
| Producer (Dart) | `HomeWidgetHandler._getTodayTasks()` → `TaskManager.getTodayTasks()` | New: an Inbox-scoped fetch → `TaskManager.getInboxTasks()` (proposed; wraps `filterTasks(DateTime.now(), true)`) |
| Consumer (native) | `ObsiWidget.GlanceContent` reads `TASKS_JSON_KEY` from Glance state | New: `InboxWidget`'s Glance content reads the corresponding Inbox key |
| Trigger points | `vault_monitor_service.dart` (on vault file change), `inbox_tasks_cubit.dart` (after in-app edits) | Same two call sites, additionally push the Inbox payload |

## Payload shape (both keys, JSON-encoded string)

A JSON array of task objects, each exactly `Task.toJsonMap()`'s shape (see `data-model.md`):

```json
[
  {
    "description": "Pay rent",
    "tags": ["home", "finance"],
    "status": "todo",
    "priority": "high",
    "created": null,
    "done": null,
    "cancelled": null,
    "due": "2026-09-25T00:00:00.000",
    "start": null,
    "scheduled": null,
    "recurrenceRule": null,
    "filePath": "/storage/emulated/0/Vault/Tasks.md",
    "fileOffset": "482"
  }
]
```

**Compatibility rule**: both consumers (`ObsiWidget`, `InboxWidget`) parse this shape with the same `TaskWrapper.fromJson`/`parseTasksFromState` logic already used for the Today widget — no per-widget parsing variant is introduced.

## Error signaling (existing, reused unchanged)

On fetch/serialization failure, the producer writes to the `"error"` key instead (see `HomeWidgetHandler.homeWidgetHandler`'s catch block) and the consumer renders that string in place of the task list. This feature does not change this error path; the Inbox path reuses the same pattern if a dedicated `"inbox_error"` key is needed, or reuses `"error"` if failures are rare enough not to warrant separating them (implementation detail for `/speckit-tasks`).
