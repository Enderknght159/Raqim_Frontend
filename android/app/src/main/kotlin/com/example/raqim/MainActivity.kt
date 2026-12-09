package com.example.raqim

import android.content.ComponentName
import android.content.Context
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * MainActivity is the real target of every launcher activity-alias and stays
 * enabled at all times. Enabling/disabling an alias therefore never disables
 * the running activity: the process and this Activity keep living, only the
 * launcher entry point changes.
 */
class MainActivity : FlutterActivity() {

    private companion object {
        const val CHANNEL = "raqim/app_icon"
        const val PREFS = "raqim_app_icon"
        const val PREF_ACTIVE = "active"
        const val TAG = "AppIcon"

        const val KEY_DEFAULT = "default"
        const val KEY_ABY = "aby"
        const val KEY_RAZI = "razi"

        const val ALIAS_SUFFIX_DEFAULT = ".LauncherDefault"
        const val ALIAS_SUFFIX_ABY = ".LauncherAby"
        const val ALIAS_SUFFIX_RAZI = ".LauncherRazi"

        val ALIASES = listOf(KEY_DEFAULT, KEY_ABY, KEY_RAZI)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setIcon" -> {
                        val alias = call.argument<String>("alias")
                        val label = call.argument<String>("label")
                        if (alias == null || alias !in ALIASES) {
                            result.error("bad_alias", "Unknown alias: $alias", null)
                            return@setMethodCallHandler
                        }
                        try {
                            applyAlias(alias, label)
                            result.success(true)
                        } catch (e: Exception) {
                            Log.e(TAG, "setIcon($alias) failed", e)
                            result.error("set_icon_failed", e.message, null)
                        }
                    }

                    "getIcon" -> {
                        try {
                            result.success(currentAlias())
                        } catch (e: Exception) {
                            Log.e(TAG, "getIcon failed", e)
                            result.error("get_icon_failed", e.message, null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    /** Enable the target alias FIRST, then disable the other two (never zero entries). */
    private fun applyAlias(alias: String, label: String?) {
        val pm = packageManager
        val target = componentFor(alias)

        // Enable first: the launcher must never be left without an enabled entry.
        pm.setComponentEnabledSetting(
            target,
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP,
        )
        for (other in ALIASES) {
            if (other == alias) continue
            pm.setComponentEnabledSetting(
                componentFor(other),
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                PackageManager.DONT_KILL_APP,
            )
        }

        prefs().edit().putString(PREF_ACTIVE, alias).apply()
        Log.i(TAG, "Active launcher alias -> $alias")

        val trimmed = label?.trim()
        if (!trimmed.isNullOrEmpty()) {
            runOnUiThread { setTitle(trimmed) }
        }
    }

    /** Persisted key wins; otherwise the explicitly ENABLED component; otherwise "default". */
    private fun currentAlias(): String {
        prefs().getString(PREF_ACTIVE, null)?.let { return it }

        val pm = packageManager
        for (alias in ALIASES) {
            val state = pm.getComponentEnabledSetting(componentFor(alias))
            if (state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED) return alias
        }
        return KEY_DEFAULT
    }

    private fun componentFor(alias: String): ComponentName {
        val suffix = when (alias) {
            KEY_ABY -> ALIAS_SUFFIX_ABY
            KEY_RAZI -> ALIAS_SUFFIX_RAZI
            else -> ALIAS_SUFFIX_DEFAULT
        }
        return ComponentName(packageName, packageName + suffix)
    }

    private fun prefs(): SharedPreferences =
        getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
