package com.scanworks.obsi

import HomeWidgetGlanceState
import HomeWidgetGlanceStateDefinition
import android.content.Context
import android.util.Log
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.core.content.edit
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalSize
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.lazy.LazyColumn
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Column
import androidx.glance.layout.Spacer
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.state.GlanceStateDefinition
import androidx.glance.text.Text
import androidx.glance.text.TextStyle

/**
 * A second, independent home-screen widget showing only Inbox tasks, alongside the
 * existing Today widget ([ObsiWidget]). Reuses the shared rendering (row, caption,
 * background/font color) from ObsiWidget.kt so both widgets look and behave identically
 * apart from their data source (spec User Story 2, FR-007–FR-009).
 */
class InboxWidget : GlanceAppWidget() {
    private val TAG = "InboxWidget"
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

        if (tasksString == null) {
            Log.i(TAG, "Inbox tasks were not fetched yet")
            return
        }

        if (errorString.isNullOrEmpty().not()) {
            prefs.edit { remove(TASKS_ERROR) }
        }

        var tasks: List<TaskWrapper> = emptyList()
        try {
            tasks = ObsiWidget.parseTasksFromState(tasksString)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to parse inbox tasks JSON", e)
            errorString = "Failed to parse tasks: ${e.message}"
        }

        WidgetContent(context, glanceId, tasks, errorString)
    }

    @Composable
    private fun WidgetContent(context: Context, glanceId: GlanceId, tasks: List<TaskWrapper>, errorString: String?) {
        val backgroundColor = getWidgetBackgroundColor(context, glanceId)
        val fontColor = getFontColor(context)
        val showMetadata = LocalSize.current.height >= METADATA_MIN_HEIGHT
        Column(
            modifier = GlanceModifier
                .background(backgroundColor)
                .padding(horizontal = 12.dp, vertical = 10.dp)
        ) {
            TaskListCaption(tasks, fontColor, "Inbox tasks")

            val minRows = 4
            val totalRows = maxOf(tasks.size, minRows)
            LazyColumn(
                modifier = GlanceModifier
                    .padding(top = 4.dp, start = 2.dp, end = 2.dp)
            ) {
                if (tasks.isEmpty() || !errorString.isNullOrEmpty()) {
                    item {
                        if (!errorString.isNullOrEmpty()) {
                            Text(errorString, style = TextStyle(color = fontColor))
                        } else {
                            Text("No tasks", style = TextStyle(color = fontColor))
                        }
                    }
                    items(minRows - 1) { _ -> Spacer(modifier = GlanceModifier.padding(vertical = 10.dp)) }
                } else {
                    items(totalRows) { i ->
                        if (i < tasks.size) {
                            RowWithCheckbox(
                                tasks[i],
                                fontColor,
                                showMetadata,
                                TASKS_JSON_KEY
                            ) { MoveToTodayButton(tasks[i]) }
                        } else {
                            Spacer(modifier = GlanceModifier.padding(vertical = 10.dp))
                        }
                    }
                }
            }
        }
    }

    /** Per-row quick action moving a task to Today (FR-010–FR-013). */
    @Composable
    private fun MoveToTodayButton(task: TaskWrapper) {
        val params = actionParametersOf(
            ActionParameters.Key<String>(MoveToTodayActionCallback.TASK_JSON_KEY) to task.toJsonObject().toString()
        )
        Image(
            provider = ImageProvider(resId = R.drawable.circular_move_today_button),
            contentDescription = "Move to Today",
            modifier = GlanceModifier
                .padding(start = 4.dp)
                .height(28.dp)
                .width(28.dp)
                .clickable(actionRunCallback<MoveToTodayActionCallback>(params))
        )
    }

    companion object {
        const val TASKS_JSON_KEY = "inbox_tasks"
        const val TASKS_ERROR = "inbox_error"
    }
}
