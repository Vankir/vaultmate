package com.scanworks.obsi

import HomeWidgetGlanceState
import HomeWidgetGlanceStateDefinition
import android.content.Context
import android.util.Log
import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.glance.GlanceId
import androidx.glance.action.ActionParameters
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.state.updateAppWidgetState
import androidx.glance.state.PreferencesGlanceStateDefinition
import org.json.JSONObject

class TaskCheckActionCallback : ActionCallback {
    private val TAG = "TaskCheckActionCallback"

    companion object {
        const val TASK_JSON_KEY = "taskJson"
        const val NEW_STATUS_KEY = "newStatus"
        /** Which cached task list (and therefore which widget) raised this action; see [RowWithCheckbox]. */
        const val LIST_KEY = "listKey"
    }

    override suspend fun onAction(
        context: Context,
        glanceId: GlanceId,
        parameters: ActionParameters
    ) {
        val taskJson = parameters[ActionParameters.Key<String>(TASK_JSON_KEY)] ?: return
        val newStatus = parameters[ActionParameters.Key(NEW_STATUS_KEY)] ?: false
        // Defaults to the Today widget's key so existing Today rows (which predate this
        // parameter) keep working unchanged.
        val listKey = parameters[ActionParameters.Key<String>(LIST_KEY)] ?: ObsiWidget.TASKS_JSON_KEY
        val changedTask = TaskWrapper.fromJson(JSONObject(taskJson))
        changedTask.updateTaskStatusInFile(newStatus)

        // Update the Glance widget's state
        updateAppWidgetState(context,
            HomeWidgetGlanceStateDefinition(), glanceId) { obsiPrefs ->
            // currentState is HomeWidgetGlanceState (or whatever your state definition provides)
            // Assuming HomeWidgetGlanceState has a 'preferences' field from home_widget plugin
            val prefs = obsiPrefs.preferences
            val tasksString = prefs.getString(listKey, null)
            Log.d(TAG, "onAction: tasksString=$tasksString")
            if (tasksString != null) {
                try {
                    val tasks = ObsiWidget.parseTasksFromState(tasksString).toMutableList()
                    var taskUpdatedInState = false
                    // Find and update the changed task
                    for (i in tasks.indices) {
                        val t = tasks[i]
                        // Ensure comparison logic is robust. Comparing file paths and offsets.
                        if (t.filePath == changedTask.filePath && t.fileOffset == changedTask.fileOffset) {
                            tasks[i] = t.copy(status = if (newStatus) "done" else "todo")
                            taskUpdatedInState = true
                            Log.d(TAG, "Task updated in Glance state: ${tasks[i]}")
                            break
                        }
                    }

                    if (!taskUpdatedInState) {
                       Log.d(TAG, "Task to update not found in Glance state: ${changedTask.filePath}")
                    }


                    ObsiWidget.saveTasksToState(listKey, tasks, prefs)
                    obsiPrefs// This is the new Preferences object to be returned
                } catch (e: Exception) {
                    Log.e(TAG, "Error processing tasks from Glance state preferences", e)
                    obsiPrefs // Return current state in case of error
                }
            } else {
                Log.w(TAG, "No '$listKey' string found in Glance state preferences.")
                obsiPrefs // Return current state if no tasks string
            }
        }

        // After updating the state, tell the right widget to recompose.
        if (listKey == InboxWidget.TASKS_JSON_KEY) {
            InboxWidget().update(context, glanceId)
            Log.d(TAG, "InboxWidget.update() called for glanceId: $glanceId")
        } else {
            ObsiWidget().update(context, glanceId)
            Log.d(TAG, "ObsiWidget.update() called for glanceId: $glanceId")
        }
    }
}


