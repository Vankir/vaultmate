package com.scanworks.obsi

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.widget.Button
import android.widget.CheckBox
import android.widget.RadioButton
import android.widget.RadioGroup

class WidgetConfigureActivity : Activity() {

    companion object {
        private const val PREFS_NAME = "obsi_widget_prefs"
        private const val PREF_PREFIX_KEY = "widget_theme_" // per-widget theme
        private const val PREF_GLOBAL_THEME_KEY = "widget_theme_global" // global theme used by Glance
        private const val PREF_TRANSPARENT_PREFIX = "widget_transparent_" // per-widget background transparency
        const val THEME_LIGHT = "light"
        const val THEME_BLACK = "black"

        /** Background opacity applied when transparency is enabled (FR-006: "default ~80% opacity"). */
        const val TRANSPARENT_ALPHA = 0.8f

        fun saveThemePref(context: Context, appWidgetId: Int, theme: String) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString(PREF_PREFIX_KEY + appWidgetId, theme).apply()
        }

        fun loadThemePref(context: Context, appWidgetId: Int, default: String = THEME_LIGHT): String {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getString(PREF_PREFIX_KEY + appWidgetId, default) ?: default
        }

        fun saveGlobalTheme(context: Context, theme: String) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putString(PREF_GLOBAL_THEME_KEY, theme).apply()
        }

        fun loadGlobalTheme(context: Context, default: String = THEME_LIGHT): String {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getString(PREF_GLOBAL_THEME_KEY, default) ?: default
        }

        fun saveTransparencyPref(context: Context, appWidgetId: Int, transparent: Boolean) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean(PREF_TRANSPARENT_PREFIX + appWidgetId, transparent).apply()
        }

        fun loadTransparencyPref(context: Context, appWidgetId: Int, default: Boolean = false): Boolean {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getBoolean(PREF_TRANSPARENT_PREFIX + appWidgetId, default)
        }
    }

    private var appWidgetId: Int = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // If the user closes the activity, the widget should not be added.
        setResult(RESULT_CANCELED)

        setContentView(R.layout.widget_configure_activity)

        // Find the widget id from the intent.
        val intent = intent
        val extras = intent.extras
        if (extras != null) {
            appWidgetId = extras.getInt(
                AppWidgetManager.EXTRA_APPWIDGET_ID,
                AppWidgetManager.INVALID_APPWIDGET_ID
            )
        }

        // If this activity was started with an invalid appWidgetId, finish.
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val themeGroup = findViewById<RadioGroup>(R.id.widget_theme_group)
        val lightRadio = findViewById<RadioButton>(R.id.widget_theme_light)
        val blackRadio = findViewById<RadioButton>(R.id.widget_theme_black)
        val transparentCheckBox = findViewById<CheckBox>(R.id.widget_transparent_background)
        val okButton = findViewById<Button>(R.id.widget_config_ok)
        val cancelButton = findViewById<Button>(R.id.widget_config_cancel)

        // Preselect current values if they exist
        when (loadThemePref(this, appWidgetId)) {
            THEME_BLACK -> blackRadio.isChecked = true
            else -> lightRadio.isChecked = true
        }
        transparentCheckBox.isChecked = loadTransparencyPref(this, appWidgetId)

        okButton.setOnClickListener {
            val selectedTheme = when (themeGroup.checkedRadioButtonId) {
                R.id.widget_theme_black -> THEME_BLACK
                else -> THEME_LIGHT
            }

            saveThemePref(this, appWidgetId, selectedTheme)
            saveGlobalTheme(this, selectedTheme)
            saveTransparencyPref(this, appWidgetId, transparentCheckBox.isChecked)

            // Notify whichever widget (Today or Inbox) actually owns this appWidgetId.
            val appWidgetManager = AppWidgetManager.getInstance(this)
            val providerClassName = appWidgetManager.getAppWidgetInfo(appWidgetId)?.provider?.className
            val receiverClass = if (providerClassName == InboxWidgetReceiver::class.java.name) {
                InboxWidgetReceiver::class.java
            } else {
                ObsiWidgetReceiver::class.java
            }
            val intentUpdate = Intent(this, receiverClass).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(appWidgetId))
            }
            sendBroadcast(intentUpdate)

            val resultValue = Intent().apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            }
            setResult(RESULT_OK, resultValue)
            finish()
        }

        cancelButton.setOnClickListener {
            finish()
        }
    }
}
