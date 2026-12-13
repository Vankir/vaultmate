# Phase 0 Research: Widget UX Refactor

All items in the Technical Context were resolvable directly from the existing codebase (no external unknowns) — this document records the decisions made and why, rather than open questions.

## 1. How to add a second (Inbox) widget

**Decision**: Add a second `GlanceAppWidget` + `GlanceAppWidgetReceiver` + `AppWidgetProviderInfo` XML trio (`InboxWidget.kt`, `InboxWidgetReceiver.kt`, `inbox_widget_provider.xml`), registered in `AndroidManifest.xml` alongside the existing Today (`ObsiWidget`/`ObsiWidgetReceiver`/`obsiditasks_widget_provider.xml`) and Notes widgets. Row rendering (metadata chips, date, priority, checkbox) is factored into shared composables so both widgets render identically apart from their data source and the Inbox-only move-to-today action.

**Rationale**: This is the exact pattern already used twice in this codebase (Tasks widget, Notes widget) — each is its own independent home-screen widget the user adds separately. Reusing it means no new architectural concept, satisfies Constitution Principle V (no new abstraction), and Android widgets are inherently independent placeable units, so "two widgets" is the natural fit for "two lists the user wants to see separately," matching what the user asked for.

**Alternatives considered**: A single widget with in-widget list switching (tabs) — rejected per the user's explicit direction to use two separate widgets instead of tabs, and because the existing widget already hardcodes "today" as its only data source, so switching would have required new state (last-selected filter) this approach avoids entirely.

## 2. Data bridge: getting Inbox tasks from Dart to the native widget

**Decision**: Extend `lib/src/core/system_widget.dart`'s `HomeWidgetHandler` with an Inbox-scoped counterpart to the existing Today path: a new fetch (reusing `TaskManager.filterTasks(DateTime.now(), true)`, the same call the in-app Inbox screen already uses) serialized to its own `HomeWidget.saveWidgetData` key (distinct from the existing `"tasks"` key) and its own `HomeWidget.updateWidget(name: 'InboxWidgetReceiver')` call. Both existing call sites that currently push Today updates (`vault_monitor_service.dart`, `inbox_tasks_cubit.dart`) also push the Inbox update.

**Rationale**: Mirrors the existing, working Today data path exactly — same serialization (`Task.toJsonMap()`), same `home_widget` package, same trigger points (vault change, in-app Inbox edits). Two independent keys/receivers avoid the two widgets racing or overwriting each other's cached state.

**Alternatives considered**: One combined payload with both lists sent together and split natively — rejected as unnecessary coupling; the two widgets already need independent refresh triggers in some cases (e.g. only-Today changed), and the existing per-widget `HomeWidget.updateWidget(name:)` call already supports targeting a specific receiver.

**New Dart-side surface worth adding**: a `TaskManager.getInboxTasks()` convenience method mirroring the existing `getTodayTasks()` (both would just wrap `filterTasks(DateTime.now(), bool)`), so the widget bridge code reads the same way on both sides and any future test coverage has a single, named entry point to target (per Constitution Principle III for new `lib/src/core` surface).

## 3. Compact date display ("Today", "19 Sep")

**Decision**: Compute the compact relative label natively in Kotlin at widget-render time, from the raw ISO date already present on `TaskWrapper` (it already carries `due`/`scheduled` fields end to end), comparing against the device's current date.

**Rationale**: Glance widgets can go a long time between data refreshes (they only update when the app pushes new state or the user acts on the widget); a label like "Today" precomputed at the last Dart-side push would silently go stale (e.g. still reading "Today" tomorrow) if computed once and cached. Computing it at render time from the raw date is always correct and needs no new dependency — it's a small date-diff, not a new formatting library.

**Alternatives considered**: Precompute the label in Dart (`intl`) before sending — rejected due to the staleness risk above; also would require re-pushing widget data at midnight for every open widget just to keep "Today" labels correct, adding complexity for no benefit over computing it natively.

## 4. Priority and tag rendering — data availability

**Decision**: No new data plumbing needed. `TaskWrapper.kt` (native) already mirrors every Dart `Task` field, including `tags` (`List<String>`) and `priority`. This feature only adds rendering (chips, icon) for fields the native model already carries.

**Rationale**: Confirmed by reading `TaskWrapper.kt` — it already round-trips `toJsonMap()`'s full field set. The only reason today's widget doesn't show this data is that `RowWithCheckbox` in `ObsiWidget.kt` never reads those fields, not that the data is missing.

## 5. "Move to Today" write mechanism

**Decision**: Add a method to `TaskWrapper.kt` analogous to the existing `updateTaskStatusInFile()` (same file-offset + regex line-edit approach against the vault markdown file), but that sets/adds a `scheduled` date marker for today instead of toggling status. Wire it into a new `MoveToTodayActionCallback.kt` (an `ActionCallback`, structurally parallel to the existing `TaskCheckActionCallback.kt`): apply the file write in the background, then refresh both the Inbox widget (task removed) and signal the Today widget to refresh (task now included) via the same `updateAppWidgetState` + `.update()` pattern already used for tap-to-complete.

**Rationale**: Reuses a proven, already-shipped mechanism (in-place markdown regex edit by file offset) rather than inventing a second way to mutate vault files from native code, which would double the surface area for Obsidian-format compatibility bugs (Constitution Principle II). The Dart side's `TaskManager`/serializer already understands a `scheduled` date field, so the marker format to write must match what `TaskManager` already parses back out (verified by re-reading the same file after the edit in `quickstart.md`, since no fixture-based test exists yet for the native writer, matching the existing status-writer precedent).

**Alternatives considered**: Route the action through the Dart engine (background isolate / Flutter background execution) instead of writing the file directly in Kotlin — rejected: the existing tap-to-complete action already proves the native-direct-write approach works without needing the Dart engine to be running, and introducing a second mechanism (Dart-side background execution) for this one action would add complexity Constitution Principle V asks to avoid.

## 6. Background transparency

**Decision**: Add an opacity value (default ~80%) applied to the existing `GlanceModifier.background(backgroundColor)` call in `WidgetContent`, exposed as a per-widget setting through the existing `WidgetConfigureActivity` configuration screen (which already has a working per-widget-id preference read/write mechanism, currently used only for the now-unused light/black selector).

**Rationale**: Reuses the existing (partially dead) configuration screen and its already-working per-`appWidgetId` preference storage, rather than building new configuration UI/storage from scratch.

**Alternatives considered**: A global (not per-widget) transparency toggle in the main app's Settings screen — rejected as less flexible (a user might want Today opaque and Inbox transparent, or different opacity per home screen), and per-widget configuration is already the established pattern here (`WidgetConfigureActivity` is already keyed by `appWidgetId`).
