package com.scanworks.obsi

import HomeWidgetGlanceStateDefinition
import android.content.Context
import android.util.Log
import androidx.glance.GlanceId
import androidx.glance.action.ActionParameters
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.state.updateAppWidgetState
import androidx.glance.appwidget.updateAll
import org.json.JSONObject
import java.time.LocalDate

/**
 * Moves an Inbox-widget task to Today: sets its scheduled date to today via a background
 * vault-file write ([TaskWrapper.updateScheduledDateInFile]), then removes it from the
 * Inbox widget's cached list and refreshes the Today widget. On failure, the task is left
 * untouched and stays visible on the Inbox widget (spec FR-010–FR-013).
 */
class MoveToTodayActionCallback : ActionCallback {
    private val TAG = "MoveToTodayActionCallback"

    companion object {
        const val TASK_JSON_KEY = "taskJson"
    }

    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters
    ) {
        val taskJson = parameters[ActionParameters.Key<String>(TASK_JSON_KEY)] ?: return
        val task = TaskWrapper.fromJson(JSONObject(taskJson))
        val success = task.updateScheduledDateInFile(LocalDate.now())

        if (!success) {
            Log.w(TAG, "Failed to move task to today; leaving it on the Inbox widget: ${task.filePath}")
            return
        }

        // Drop the task from the Inbox widget's cached list so it disappears immediately.
        updateAppWidgetState(context, HomeWidgetGlanceStateDefinition(), glanceId) { obsiPrefs ->
            val prefs = obsiPrefs.preferences
            val tasksString = prefs.getString(InboxWidget.TASKS_JSON_KEY, null)
            if (tasksString != null) {
                try {
                    val remaining = ObsiWidget.parseTasksFromState(tasksString)
                        .filterNot { it.filePath == task.filePath && it.fileOffset == task.fileOffset }
                    ObsiWidget.saveTasksToState(InboxWidget.TASKS_JSON_KEY, remaining, prefs)
                } catch (e: Exception) {
                    Log.e(TAG, "Error removing moved task from Inbox Glance state", e)
                }
            }
            obsiPrefs
        }

        InboxWidget().update(context, glanceId)
        // This action always originates on the Inbox widget, so there's no Today glanceId
        // available here; refresh every placed Today widget instance instead.
        ObsiWidget().updateAll(context)
        Log.i(TAG, "Task moved to today: ${task.filePath}")
    }
}
