package com.pulsar.kikite

import android.Manifest
import android.annotation.SuppressLint
import android.app.SearchManager
import android.app.UiModeManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.media.MediaRouter2
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import android.view.Display
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import com.ryanheise.audioservice.AudioService
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference
import java.util.Collections
import java.util.WeakHashMap

class MainActivity : AudioServiceActivity() {
    private val deepLinkChannel = "kikite/deeplink"
    private val appIconChannel = "kikite/app_icon"
    private val castPermissionsChannel = "com.pulsar.kikite/cast_permissions"
    private val deviceInfoChannel = "kikite/device_info"
    private val batteryChannel = "com.pulsar.kikite/battery"
    private val notificationsChannel = "com.pulsar.kikite/notifications"
    private val platformModeChannel = "com.pulsar.kikite/platform_mode"
    private val outputSwitcherChannel = "kikite/output_switcher"
    private val permissionsPrefsName = "kikite_permissions"
    private val prefPostNotificationsRequested = "post_notifications_requested"
    private val reqNearbyWifiDevices = 4102
    private val reqPostNotifications = 4103
    private var methodChannel: MethodChannel? = null
    private val uiBoundChannels = mutableListOf<MethodChannel>()
    private var storageFolderPlugin: StorageFolderPlugin? = null
    private var visualizerPlugin: VisualizerPlugin? = null
    private var androidUpdaterPlugin: AndroidUpdaterPlugin? = null
    private var initialLink: String? = null
    private var pendingVoiceSearch: String? = null
    private var activeEngine: FlutterEngine? = null
    private var pendingNearbyWifiResult: MethodChannel.Result? = null
    private var pendingPostNotificationsResult: MethodChannel.Result? = null
    private var postNotificationsRequestInFlight: Boolean = false

    private val launcherAliases = mapOf(
        "teal" to "com.pulsar.kikite.LauncherTeal",
        "green" to "com.pulsar.kikite.LauncherGreen",
        "blue" to "com.pulsar.kikite.LauncherBlue",
        "purple" to "com.pulsar.kikite.LauncherPurple",
        "orange" to "com.pulsar.kikite.LauncherOrange",
        "pink" to "com.pulsar.kikite.LauncherPink",
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        // If a previous MainActivity was swiped away while playback was idle
        // and its cached FlutterEngine somehow survived in detached state
        // (e.g. SystemUI MediaBrowser kept AudioService alive), dispose that
        // stale engine before attaching so we start with a clean surface and
        // fresh LifecycleChannel instead of reattaching to a frozen engine.
        if (detachedWhileIdle && !playbackActive && !KikiteAudioTap.hasPlayingSink() && activeActivity?.get() == null) {
            detachedWhileIdle = false
            disposeCachedEngineAndIdleService()
        }
        val existingCached = FlutterEngineCache.getInstance().get(AudioServicePlugin.getFlutterEngineId())
        if (existingCached != null && !existingCached.dartExecutor.isExecutingDart) {
            disposeCachedEngineAndIdleService()
        }
        val engine = AudioServicePlugin.getFlutterEngine(this)
        super.onCreate(savedInstanceState)
        if (activeEngine == null) {
            activeActivity = WeakReference(this)
            activeEngine = flutterEngine ?: engine
        }
        WindowCompat.setDecorFitsSystemWindows(window, false)
        enableHighRefreshRate()
        window.decorView.post {
            if (!isFinishing && !isDestroyed) {
                requestNotificationPermissionOnLaunchIfNeeded()
            }
        }
    }

    private fun wakeFlutterLifecycle(requireFocus: Boolean) {
        if (isFinishing || isDestroyed) return
        val engine = activeEngine ?: flutterEngine ?: return
        if (!requireFocus || hasWindowFocus()) {
            engine.lifecycleChannel.aWindowIsFocused()
            engine.lifecycleChannel.appIsResumed()
        }
    }

    override fun onStart() {
        super.onStart()
        visualizerPlugin?.onHostStart()
    }

    override fun onStop() {
        visualizerPlugin?.onHostStop()
        super.onStop()
    }

    override fun onResume() {
        super.onResume()
        // Guard against Flutter's LifecycleChannel staying stuck in INACTIVE /
        // DETACHED when reattaching a fresh Activity to a surviving cached
        // engine (e.g. reopened while background audio is playing).
        wakeFlutterLifecycle(requireFocus = false)
        window.decorView.post {
            wakeFlutterLifecycle(requireFocus = false)
        }
    }

    override fun onPostResume() {
        super.onPostResume()
        wakeFlutterLifecycle(requireFocus = false)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            wakeFlutterLifecycle(requireFocus = false)
        }
    }

    private fun disposeCachedEngineAndIdleService() {
        try {
            AudioServicePlugin.disposeFlutterEngine()
        } catch (_: Throwable) {
        }
        try {
            // Double-check cache removal in case disposeFlutterEngine returned early.
            val engineId = AudioServicePlugin.getFlutterEngineId()
            val cached = FlutterEngineCache.getInstance().get(engineId)
            if (cached != null && activeActivity?.get() == null) {
                FlutterEngineCache.getInstance().remove(engineId)
                cached.destroy()
            }
        } catch (_: Throwable) {
        }
        try {
            stopService(Intent(applicationContext, AudioService::class.java))
        } catch (_: Throwable) {
        }
    }

    override fun getCachedEngineId(): String = AudioServicePlugin.getFlutterEngineId()

    override fun shouldDestroyEngineWithHost(): Boolean = false

    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val currentDisplay: Display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display ?: return
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay ?: return
        }
        val activeMode = currentDisplay.mode ?: return
        val bestMode = currentDisplay.supportedModes
            .filter {
                it.physicalWidth == activeMode.physicalWidth &&
                    it.physicalHeight == activeMode.physicalHeight
            }
            .maxByOrNull { it.refreshRate }
            ?: return
        if (bestMode.modeId != activeMode.modeId && bestMode.refreshRate > activeMode.refreshRate) {
            val params = window.attributes
            params.preferredDisplayModeId = bestMode.modeId
            window.attributes = params
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        activeActivity = WeakReference(this)
        activeEngine = flutterEngine
        if (KikiteAudioTap.hasPlayingSink()) {
            playbackActive = true
            detachedWhileIdle = false
        }
        val dartAlreadyReady = isDartReady(flutterEngine)
        val launchLink = intent?.dataString
        val launchVoiceSearch = extractVoiceSearchQuery(intent)

        uiBoundChannels.clear()
        fun registerUiChannel(name: String, handler: MethodChannel.MethodCallHandler): MethodChannel {
            return MethodChannel(flutterEngine.dartExecutor.binaryMessenger, name).also { ch ->
                ch.setMethodCallHandler(handler)
                uiBoundChannels.add(ch)
            }
        }

        methodChannel = registerUiChannel(deepLinkChannel) { call, result ->
            when (call.method) {
                "getInitialLink" -> {
                    markDartReady(flutterEngine)
                    result.success(initialLink)
                    initialLink = null
                }
                "getPendingVoiceSearch" -> {
                    markDartReady(flutterEngine)
                    result.success(pendingVoiceSearch)
                    pendingVoiceSearch = null
                }
                else -> result.notImplemented()
            }
        }

        if (dartAlreadyReady) {
            if (!launchLink.isNullOrEmpty()) {
                methodChannel?.invokeMethod("onLink", launchLink)
            }
            if (!launchVoiceSearch.isNullOrEmpty()) {
                methodChannel?.invokeMethod("onVoiceSearch", launchVoiceSearch)
            }
        } else {
            initialLink = launchLink
            pendingVoiceSearch = launchVoiceSearch
        }
        registerUiChannel(appIconChannel) { call, result ->
            if (call.method == "setAccentIcon") {
                val accentId = call.arguments as? String ?: "teal"
                setAccentLauncherIcon(accentId)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        registerUiChannel(castPermissionsChannel) { call, result ->
            if (call.method == "ensureNearbyWifiPermission") {
                ensureNearbyWifiPermission(result)
            } else {
                result.notImplemented()
            }
        }
        bindBackgroundSafeChannels(flutterEngine, applicationContext)
        registerUiChannel(deviceInfoChannel) { call, result ->
            if (call.method == "getDeviceName") {
                result.success(resolveAndroidDeviceName())
            } else {
                result.notImplemented()
            }
        }
        registerUiChannel(batteryChannel) { call, result ->
            when (call.method) {
                "isIgnoringBatteryOptimizations" -> {
                    result.success(isIgnoringBatteryOptimizations())
                }
                "requestIgnoreBatteryOptimizations" -> {
                    result.success(requestIgnoreBatteryOptimizations())
                }
                else -> result.notImplemented()
            }
        }
        registerUiChannel(notificationsChannel) { call, result ->
            when (call.method) {
                "isNotificationPermissionGranted" -> {
                    result.success(isNotificationPermissionGranted())
                }
                "ensureNotificationPermission" -> {
                    val force = when (val args = call.arguments) {
                        is Boolean -> args
                        is Map<*, *> -> args["force"] == true
                        else -> false
                    }
                    ensureNotificationPermission(result, force = force)
                }
                else -> result.notImplemented()
            }
        }
        registerUiChannel(platformModeChannel) { call, result ->
            when (call.method) {
                "isTelevision" -> result.success(isTelevisionDevice())
                else -> result.notImplemented()
            }
        }
        registerUiChannel(outputSwitcherChannel) { call, result ->
            when (call.method) {
                "showOutputSwitcher" -> result.success(showSystemOutputSwitcher())
                else -> result.notImplemented()
            }
        }
        storageFolderPlugin?.dispose()
        storageFolderPlugin = StorageFolderPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
        visualizerPlugin?.dispose()
        visualizerPlugin = VisualizerPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
        androidUpdaterPlugin?.dispose()
        androidUpdaterPlugin = AndroidUpdaterPlugin(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    private fun isTelevisionDevice(): Boolean {
        val uiModeManager = getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
        val isTvUiMode = uiModeManager?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION
        val hasLeanback = packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
        return isTvUiMode || hasLeanback
    }

    private fun showSystemOutputSwitcher(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                if (MediaRouter2.getInstance(this).showSystemOutputSwitcher()) {
                    return true
                }
            } catch (_: Throwable) {
                // Fall back to system volume / Bluetooth settings below.
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                startActivity(Intent(Settings.Panel.ACTION_VOLUME))
                return true
            } catch (_: Throwable) {
                // Fall through to Bluetooth settings.
            }
        }
        return try {
            startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return true
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    @SuppressLint("BatteryLife")
    private fun requestIgnoreBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        if (isIgnoringBatteryOptimizations()) return true
        return try {
            val intent = Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:$packageName"),
            )
            startActivity(intent)
            true
        } catch (_: Throwable) {
            try {
                val fallback = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                startActivity(fallback)
                true
            } catch (_: Throwable) {
                false
            }
        }
    }

    private fun resolveAndroidDeviceName(): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N_MR1) {
            try {
                val configured = Settings.Global.getString(
                    contentResolver,
                    Settings.Global.DEVICE_NAME,
                )?.trim()
                if (!configured.isNullOrEmpty() && !configured.equals("localhost", ignoreCase = true)) {
                    return configured
                }
            } catch (_: Throwable) {
            }
        }
        val model = Build.MODEL?.trim().orEmpty()
        return if (model.isNotEmpty()) model else "Android"
    }

    override fun onDestroy() {
        val isCurrentOwner = activeActivity?.get() === this
        if (isCurrentOwner) {
            activeActivity = null
            for (channel in uiBoundChannels) {
                channel.setMethodCallHandler(null)
            }
        }
        uiBoundChannels.clear()
        methodChannel = null
        activeEngine = null
        pendingNearbyWifiResult?.success(false)
        pendingNearbyWifiResult = null
        postNotificationsRequestInFlight = false
        pendingPostNotificationsResult?.success(false)
        pendingPostNotificationsResult = null
        androidUpdaterPlugin?.dispose(clearChannelHandlers = isCurrentOwner)
        androidUpdaterPlugin = null
        visualizerPlugin?.dispose(clearChannelHandlers = isCurrentOwner)
        visualizerPlugin = null
        storageFolderPlugin?.dispose(clearChannelHandlers = isCurrentOwner)
        storageFolderPlugin = null
        val isPlayingNow = playbackActive || KikiteAudioTap.hasPlayingSink()
        val shouldCleanIdleEngine = isCurrentOwner && !isChangingConfigurations && !isPlayingNow
        super.onDestroy()
        if (shouldCleanIdleEngine) {
            detachedWhileIdle = true
            disposeCachedEngineAndIdleService()
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (storageFolderPlugin?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun isNotificationPermissionGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasRequestedNotificationPermission(): Boolean {
        return getSharedPreferences(permissionsPrefsName, Context.MODE_PRIVATE)
            .getBoolean(prefPostNotificationsRequested, false)
    }

    private fun markNotificationPermissionRequested() {
        getSharedPreferences(permissionsPrefsName, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(prefPostNotificationsRequested, true)
            .apply()
    }

    private fun requestNotificationPermissionOnLaunchIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (isNotificationPermissionGranted()) return
        if (hasRequestedNotificationPermission()) return
        if (postNotificationsRequestInFlight) return
        markNotificationPermissionRequested()
        postNotificationsRequestInFlight = true
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            reqPostNotifications,
        )
    }

    private fun ensureNotificationPermission(result: MethodChannel.Result, force: Boolean) {
        if (isNotificationPermissionGranted()) {
            result.success(true)
            return
        }
        if (isFinishing || isDestroyed) {
            result.success(false)
            return
        }
        if (postNotificationsRequestInFlight) {
            pendingPostNotificationsResult?.success(false)
            pendingPostNotificationsResult = result
            return
        }
        if (!force && hasRequestedNotificationPermission()) {
            result.success(false)
            return
        }
        markNotificationPermissionRequested()
        pendingPostNotificationsResult?.success(false)
        pendingPostNotificationsResult = result
        postNotificationsRequestInFlight = true
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            reqPostNotifications,
        )
    }

    private fun ensureNearbyWifiPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.NEARBY_WIFI_DEVICES,
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        if (isFinishing || isDestroyed) {
            result.success(false)
            return
        }
        pendingNearbyWifiResult?.success(false)
        pendingNearbyWifiResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.NEARBY_WIFI_DEVICES),
            reqNearbyWifiDevices,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == reqPostNotifications) {
            postNotificationsRequestInFlight = false
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPostNotificationsResult?.success(granted)
            pendingPostNotificationsResult = null
            return
        }
        if (requestCode == reqNearbyWifiDevices) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNearbyWifiResult?.success(granted)
            pendingNearbyWifiResult = null
            return
        }
        visualizerPlugin?.onRequestPermissionsResult(requestCode, grantResults)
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
        val engine = activeEngine
        val ready = engine != null && isDartReady(engine)

        val voiceQuery = extractVoiceSearchQuery(intent)
        if (!voiceQuery.isNullOrEmpty()) {
            if (ready && methodChannel != null) {
                methodChannel?.invokeMethod("onVoiceSearch", voiceQuery)
            } else {
                pendingVoiceSearch = voiceQuery
            }
        }

        val link = intent.dataString
        if (!link.isNullOrEmpty()) {
            if (ready && methodChannel != null) {
                methodChannel?.invokeMethod("onLink", link)
            } else {
                initialLink = link
            }
        }
    }

    private fun extractVoiceSearchQuery(intent: Intent?): String? {
        if (intent?.action != MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH) {
            return null
        }
        return intent.getStringExtra(SearchManager.QUERY)?.trim()?.takeIf { it.isNotEmpty() }
    }

    companion object {
        private const val MEDIA_ART_CHANNEL = "com.pulsar.kikite/media_art"
        private const val ANDROID_LIFECYCLE_CHANNEL = "com.pulsar.kikite/android_lifecycle"
        private const val MEDIA_WIDGET_CHANNEL = "com.pulsar.kikite/media_widget"
        private const val AUDIO_DSP_CHANNEL = "kikite/audio_dsp"

        private var activeActivity: WeakReference<MainActivity>? = null

        @Volatile
        private var playbackActive: Boolean = false

        @Volatile
        private var detachedWhileIdle: Boolean = false

        private val dartReadyEngines: MutableSet<FlutterEngine> =
            Collections.synchronizedSet(Collections.newSetFromMap(WeakHashMap()))

        private fun isDartReady(engine: FlutterEngine): Boolean =
            dartReadyEngines.contains(engine)

        private fun markDartReady(engine: FlutterEngine) {
            dartReadyEngines.add(engine)
        }

        /**
         * Registers channels that only need [applicationContext] and must keep
         * serving background playback (Android Auto, widget, lifecycle sync)
         * after [MainActivity] is destroyed, without capturing any Activity
         * or Window reference.
         */
        private fun bindBackgroundSafeChannels(
            flutterEngine: FlutterEngine,
            appContext: Context,
        ) {
            val messenger = flutterEngine.dartExecutor.binaryMessenger
            MethodChannel(messenger, MEDIA_ART_CHANNEL).setMethodCallHandler { call, result ->
                when (call.method) {
                    "setAllowedOrigins" -> {
                        val rawOrigins = when (val args = call.arguments) {
                            is List<*> -> args.filterIsInstance<String>()
                            is Map<*, *> -> (args["origins"] as? List<*>)?.filterIsInstance<String>() ?: emptyList()
                            else -> emptyList()
                        }
                        MediaItemContentProvider.setAllowedOrigins(appContext, rawOrigins)
                        result.success(null)
                    }
                    "getArtAuthority" -> {
                        result.success("${appContext.packageName}.media")
                    }
                    else -> result.notImplemented()
                }
            }
            MethodChannel(messenger, ANDROID_LIFECYCLE_CHANNEL).setMethodCallHandler { call, result ->
                when (call.method) {
                    "setPlaybackActive" -> {
                        val playing = when (val args = call.arguments) {
                            is Boolean -> args
                            is Map<*, *> -> args["playing"] == true
                            else -> false
                        }
                        playbackActive = playing
                        if (playing) {
                            detachedWhileIdle = false
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
            MethodChannel(messenger, AUDIO_DSP_CHANNEL).setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateDsp" -> {
                        val args = call.arguments as? Map<*, *>
                        if (args != null) {
                            KikiteDspStore.updateFromMap(args)
                        }
                        result.success(true)
                    }
                    "getDspState" -> {
                        result.success(KikiteDspStore.current.toMap())
                    }
                    "resetDsp" -> {
                        KikiteDspStore.reset()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
            MethodChannel(messenger, MEDIA_WIDGET_CHANNEL).setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateWidget" -> {
                        val args = call.arguments as? Map<*, *>
                        if (args != null) {
                            val hasTrack = args["hasTrack"] == true
                            val title = args["title"] as? String ?: ""
                            val artist = args["artist"] as? String ?: ""
                            val album = args["album"] as? String ?: ""
                            val playing = args["playing"] == true
                            val artUri = args["artUri"] as? String
                            KikiteMediaWidgetUpdater.updateState(
                                context = appContext,
                                hasTrack = hasTrack,
                                title = title,
                                artist = artist,
                                album = album,
                                playing = playing,
                                artUri = artUri,
                            )
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }
}
