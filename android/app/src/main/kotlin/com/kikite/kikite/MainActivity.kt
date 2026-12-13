package com.kikite.kikite

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val deepLinkChannel = "kikite/deeplink"
    private val appIconChannel = "kikite/app_icon"
    private var methodChannel: MethodChannel? = null
    private var initialLink: String? = null

    private val launcherAliases = mapOf(
        "teal" to "com.kikite.kikite.LauncherTeal",
        "green" to "com.kikite.kikite.LauncherGreen",
        "blue" to "com.kikite.kikite.LauncherBlue",
        "purple" to "com.kikite.kikite.LauncherPurple",
        "orange" to "com.kikite.kikite.LauncherOrange",
        "pink" to "com.kikite.kikite.LauncherPink",
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialLink = intent?.dataString
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deepLinkChannel).apply {
            setMethodCallHandler { call, result ->
                if (call.method == "getInitialLink") {
                    result.success(initialLink)
                    initialLink = null
                } else {
                    result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, appIconChannel).setMethodCallHandler { call, result ->
            if (call.method == "setAccentIcon") {
                val accentId = call.arguments as? String ?: "teal"
                setAccentLauncherIcon(accentId)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    private fun setAccentLauncherIcon(accentId: String) {
        val targetId = if (launcherAliases.containsKey(accentId)) accentId else "teal"
        val pm = applicationContext.packageManager
        val pkg = applicationContext.packageName

        fun isEffectivelyEnabled(id: String, cls: String): Boolean {
            val state = pm.getComponentEnabledSetting(ComponentName(pkg, cls))
            return when (state) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED -> false
                else -> id == "teal"
            }
        }

        val targetCls = launcherAliases.getValue(targetId)
        val targetCn = ComponentName(pkg, targetCls)
        if (!isEffectivelyEnabled(targetId, targetCls)) {
            pm.setComponentEnabledSetting(
                targetCn,
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
        for ((id, cls) in launcherAliases) {
            if (id == targetId) continue
            if (isEffectivelyEnabled(id, cls)) {
                pm.setComponentEnabledSetting(
                    ComponentName(pkg, cls),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = intent.dataString ?: return
        methodChannel?.invokeMethod("onLink", link)
    }
}
