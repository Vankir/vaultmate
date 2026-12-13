package com.scanworks.obsi

import HomeWidgetGlanceState
import HomeWidgetGlanceStateDefinition
import android.content.Context
import android.content.SharedPreferences
import android.util.Log
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.core.content.edit
import androidx.compose.ui.unit.DpSize
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.GlanceTheme
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.CheckBox
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.lazy.LazyColumn
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.color.ColorProviders
import androidx.glance.currentState
import androidx.glance.layout.Alignment.Companion.CenterVertically
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import org.json.JSONArray
import androidx.compose.ui.unit.sp
import java.time.LocalDate
import java.time.format.DateTimeFormatter


/**
 * Shared across all task widgets (Today, Inbox) so they render identically apart from
 * their data source and any widget-specific actions. Kept as top-level functions (rather
 * than private members of [ObsiWidget]) so [InboxWidget] can call them directly.
 */
@Composable
fun getWidgetBackgroundColor(context: Context, glanceId: GlanceId): ColorProvider {
    val baseColor = GlanceTheme.colors.background
    val appWidgetId = try {
        GlanceAppWidgetManager(context).getAppWidgetId(glanceId)
    } catch (e: Exception) {
        null
    }
    val transparent = appWidgetId != null &&
        WidgetConfigureActivity.loadTransparencyPref(context, appWidgetId)
    return if (transparent) {
        ColorProvider(baseColor.getColor(context).copy(alpha = WidgetConfigureActivity.TRANSPARENT_ALPHA))
    } else {
        baseColor
    }
}

@Composable
fun getFontColor(context: Context): ColorProvider {
    // val prefs = context.getSharedPreferences("obsi_widget_prefs", Context.MODE_PRIVATE)
    // val theme = prefs.getString("widget_theme_global", WidgetConfigureActivity.THEME_LIGHT)
    //     ?: WidgetConfigureActivity.THEME_LIGHT
     return GlanceTheme.colors.onBackground
    // return when (theme) {

    //     WidgetConfigureActivity.THEME_BLACK -> GlanceTheme.colors.onBackground
    //     else -> GlanceTheme.colors.onBackground
    // }
}

/** Maximum number of tag chips shown per row; extra tags collapse into a "+N" chip (FR-001, spec Edge Cases). */
private const val MAX_VISIBLE_TAGS = 3

/** Below this widget height, secondary metadata (tags/date/priority) is hidden so title+checkbox stay legible (spec Edge Cases). */
val METADATA_MIN_HEIGHT = 150.dp

private fun parseIsoDate(iso: String?): LocalDate? {
    if (iso.isNullOrBlank()) return null
    return try {
        LocalDate.parse(iso.take(10))
    } catch (e: Exception) {
        null
    }
}

private fun formatCompactDate(date: LocalDate): String {
    val today = LocalDate.now()
    return when (date) {
        today -> "Today"
        today.plusDays(1) -> "Tomorrow"
        today.minusDays(1) -> "Yesterday"
        else -> date.format(DateTimeFormatter.ofPattern("d MMM"))
    }
}

/** Renders `task.tags` as small chips, per FR-001. Truncates to [MAX_VISIBLE_TAGS] with a "+N" overflow chip. */
@Composable
fun TagChips(tags: List<String>, fontColor: ColorProvider) {
    if (tags.isEmpty()) return
    Row {
        val visible = tags.take(MAX_VISIBLE_TAGS)
        val overflow = tags.size - visible.size
        for (tag in visible) {
            Text(
                text = "#$tag",
                modifier = GlanceModifier
                    .padding(end = 4.dp)
                    .background(GlanceTheme.colors.secondaryContainer)
                    .cornerRadius(8.dp)
                    .padding(horizontal = 6.dp, vertical = 1.dp),
                style = TextStyle(color = GlanceTheme.colors.onSecondaryContainer, fontSize = 11.sp)
            )
        }
        if (overflow > 0) {
            Text(
                text = "+$overflow",
                style = TextStyle(color = fontColor, fontSize = 11.sp)
            )
        }
    }
}

/** Renders a compact due/scheduled date with an icon matching the vault's own markdown marker (FR-002). */
@Composable
fun CompactDateLabel(due: String?, scheduled: String?, fontColor: ColorProvider) {
    val dueDate = parseIsoDate(due)
    val scheduledDate = parseIsoDate(scheduled)
    val (date, icon) = when {
        dueDate != null -> dueDate to "📅" // 📅, matches MarkdownTaskMarkers.dueDateMarker
        scheduledDate != null -> scheduledDate to "⏳" // ⏳, matches MarkdownTaskMarkers.scheduledDateMarker
        else -> return
    }
    Text(
        text = "$icon ${formatCompactDate(date)}",
        style = TextStyle(color = fontColor, fontSize = 12.sp)
    )
}

/** Renders a priority indicator only for High/Highest (FR-003, spec Assumptions); nothing for other levels. */
@Composable
fun PriorityIndicator(priority: String) {
    val marker = when (priority) {
        "highest" -> "🔺" // 🔺, matches MarkdownTaskMarkers' highest-priority marker
        "high" -> "⏫" // ⏫, matches MarkdownTaskMarkers' high-priority marker
        else -> return
    }
    Text(text = marker, style = TextStyle(fontSize = 14.sp))
}

/** Shared caption row (app icon, title + done/total count, add-task button) for any task widget. */
@Composable
fun TaskListCaption(tasks: List<TaskWrapper>, fontColor: ColorProvider, title: String) {
    Row(
        modifier = GlanceModifier
            .fillMaxWidth()
            .padding(bottom = 6.dp),
        verticalAlignment = CenterVertically
    ) {
        // App icon and name on the left, both clickable to launch MainActivity
        val launchAppAction = actionStartActivity(MainActivity::class.java)
        Image(
            provider = ImageProvider(resId = R.drawable.ic_launcher),
            contentDescription = "Obsi icon",
            modifier = GlanceModifier
                .height(24.dp)
                .width(24.dp)
                .clickable(launchAppAction)
        )
        val doneCount = tasks.count { it.status == "done" }
        val totalCount = tasks.size
        Text(
            text = if (totalCount > 0) "$title $doneCount/$totalCount" else title,
            modifier = GlanceModifier
                .padding(start = 6.dp, end = 8.dp)
                .clickable(launchAppAction),
            style = TextStyle(
                color = fontColor,
                fontWeight = FontWeight.Bold,
                fontSize = 18.sp
            )
        )
        Spacer(modifier = GlanceModifier.defaultWeight())
        Image(
            provider = ImageProvider(resId = R.drawable.circular_add_button),
            contentDescription = "Add task",
            modifier = GlanceModifier
                .height(32.dp)
                .width(32.dp)
                .clickable(actionRunCallback<AddTaskActionCallback>())
        )
    }
}

@Composable
fun RowWithCheckbox(
    task: TaskWrapper,
    fontColor: ColorProvider,
    showMetadata: Boolean = true,
    listKey: String = ObsiWidget.TASKS_JSON_KEY,
    trailingAction: (@Composable () -> Unit)? = null
) {
    Column(
        modifier = GlanceModifier
            .fillMaxWidth()
            .padding(vertical = 4.dp)
    ) {
        Row(modifier = GlanceModifier.fillMaxWidth()) {
            val checkboxParams = actionParametersOf(
                ActionParameters.Key<String>(TaskCheckActionCallback.TASK_JSON_KEY) to task.toJsonObject().toString(),
                ActionParameters.Key<Boolean>(TaskCheckActionCallback.NEW_STATUS_KEY) to (task.status != "done"),
                ActionParameters.Key<String>(TaskCheckActionCallback.LIST_KEY) to listKey
            )

            val openTaskParams = actionParametersOf(
                ActionParameters.Key<String>(OpenTaskActionCallback.TASK_JSON_KEY) to task.toJsonObject().toString()
            )

            CheckBox(
                checked = task.status == "done",
                onCheckedChange = actionRunCallback<TaskCheckActionCallback>(checkboxParams)
            )
            Text(
                text = task.description,
                modifier = GlanceModifier
                    .padding(start = 4.dp)
                    .clickable(actionRunCallback<OpenTaskActionCallback>(openTaskParams)),
                style = TextStyle(
                         color = fontColor,
                         fontSize = 16.sp)
            )
            Spacer(modifier = GlanceModifier.defaultWeight())
            if (showMetadata) {
                PriorityIndicator(task.priority)
            }
            trailingAction?.invoke()
        }

        val hasTags = task.tags.isNotEmpty()
        val hasDate = task.due != null || task.scheduled != null
        if (showMetadata && (hasTags || hasDate)) {
            Row(
                modifier = GlanceModifier
                    .fillMaxWidth()
                    .padding(start = 32.dp, top = 2.dp)
            ) {
                CompactDateLabel(task.due, task.scheduled, fontColor)
                if (hasDate && hasTags) {
                    Spacer(modifier = GlanceModifier.width(6.dp))
                }
                TagChips(task.tags, fontColor)
            }
        }
    }
}

class ObsiWidget : GlanceAppWidget() {
    private val TAG = "ObsiWidget"
    override val sizeMode = SizeMode.Responsive(
        setOf(DpSize(170.dp, 110.dp), DpSize(250.dp, 180.dp))
    )
    override val stateDefinition: GlanceStateDefinition<*>
        get() = HomeWidgetGlanceStateDefinition()

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        provideContent {
            GlanceContent(context, id, currentState())
        }
    }

    @Composable
    private fun GlanceContent(context: Context, glanceId: GlanceId, currentState: HomeWidgetGlanceState) {

        val prefs = currentState.preferences
        val tasksString = prefs.getString(TASKS_JSON_KEY, null)
        var errorString = prefs.getString(TASKS_ERROR, null)

        //tasks was not fetched yet
        if(tasksString == null){
            Log.i(TAG, "Tasks were not fetched yet")
            //requestTasks(context)
            return
        }

        if(errorString.isNullOrEmpty().not()) {
            prefs.edit { remove(TASKS_ERROR) }
        }

        Log.d(TAG, "GlanceContent with tasks: $tasksString")

        var tasks:List<TaskWrapper> = emptyList()
        try{
            tasks = parseTasksFromState(tasksString)

        } catch (e: Exception) {
            Log.e(TAG, "Failed to parse tasks JSON", e)
            errorString = "Failed to parse tasks: ${e.message}"
        }



        WidgetContent(context, glanceId, tasks, errorString)
    }

    @Composable
    private fun WidgetContent(context: Context, glanceId: GlanceId, tasks: List<TaskWrapper>, errorString: String?) {
        val backgroundColor = getWidgetBackgroundColor(context, glanceId)
        var fontColor = getFontColor(context)
        val showMetadata = LocalSize.current.height >= METADATA_MIN_HEIGHT
        Column(
            modifier = GlanceModifier
                .background(backgroundColor)
                .padding(horizontal = 12.dp, vertical = 10.dp)
        ) {
            TaskListCaption(tasks, fontColor, "Today tasks")

            val minRows = 4 // Adjust this value to match your widget's visible rows
            val totalRows = maxOf(tasks.size, minRows)
            LazyColumn(
                modifier = GlanceModifier
                    .padding(top = 4.dp, start = 2.dp, end = 2.dp)
            ) {
                if (tasks.isEmpty() ||
                    !errorString.isNullOrEmpty()
                ) {
                    item {
                        if (!errorString.isNullOrEmpty()) {
                            Text(errorString, style = TextStyle(color = fontColor))
                        } else {
                            Text("No tasks", style = TextStyle(color = fontColor))
                        }
                    }
                    // Fill with empty rows
                    items(minRows - 1) { _ -> Spacer(modifier = GlanceModifier.padding(vertical = 10.dp)) }
                } else {

                    items(totalRows){ i ->
                        if (i < tasks.size) {
                            RowWithCheckbox(tasks[i], fontColor, showMetadata)
                        } else {
                            // Add empty space rows to fill widget
                            Spacer(modifier = GlanceModifier.padding(vertical = 10.dp))
                        }
                    }
                }
            }
        }
    }

    companion object {
        const val TASKS_JSON_KEY = "tasks"
        const val TASKS_ERROR = "error"

        @JvmStatic
        fun parseTasksFromState(tasksString: String): List<TaskWrapper> {
            Log.d("ObsiWidget", "parseTasksFromState: tasksString=$tasksString")
            if (tasksString.isEmpty()) return emptyList()
            val jsonArray = JSONArray(tasksString)
            return List(jsonArray.length()) { i ->
                TaskWrapper.fromJson(jsonArray.getJSONObject(i))
            }
        }

        @JvmStatic
        fun saveTasksToState(tasksString: String, tasks: List<TaskWrapper>, prefs: SharedPreferences) {
            val jsonArray = JSONArray()
            for (task in tasks) {
                jsonArray.put(task.toJsonObject())
            }
            val tasksJsonString = jsonArray.toString()
            Log.d("ObsiWidget", "saveTasksToState: tasksString=$tasksString, tasks=$tasksJsonString")
            prefs.edit {
                putString(tasksString, tasksJsonString)
            }
        }
    }

    // private fun requestTasks(context: Context){
    //     Log.d(TAG, "requestTasks")
    //     val backgroundIntent = HomeWidgetBackgroundIntent.getBroadcast(context,
    //         "obsiWidget://request_tasks".toUri())
    //     backgroundIntent.send()
    // }
}

