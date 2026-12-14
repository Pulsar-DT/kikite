package com.pulsar.kikite

import android.app.Activity
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.Settings
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku
import java.io.File
import java.io.FileInputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

/**
 * Two-tier Android APK self-updater:
 * 1. When Shizuku is running and authorized, streams the APK via a
 *    [ShizukuInstallerService] UserService (`pm install -r -S <size>`) for a
 *    zero-prompt in-place update.
 * 2. Otherwise falls back to Android's standard [PackageInstaller] session API
 *    (prompting for `ACTION_MANAGE_UNKNOWN_APP_SOURCES` first if needed).
 */
class AndroidUpdaterPlugin(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, CHANNEL_NAME)
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPermResult: MethodChannel.Result? = null
    @Volatile
    private var disposed = false

    private val pendingPermTimeoutRunnable = Runnable {
        Log.w(TAG, "Shizuku permission request timed out after ${SHIZUKU_PERM_TIMEOUT_MS}ms")
        resolvePendingPerm(
            granted = false,
            status = "timeout",
            message = "Shizuku permission prompt timed out. Open Shizuku → Authorized applications to allow Kikite.",
        )
    }

    private fun resolvePendingPerm(
        granted: Boolean,
        status: String,
        message: String,
    ) {
        mainHandler.removeCallbacks(pendingPermTimeoutRunnable)
        val pending = pendingPermResult ?: return
        pendingPermResult = null
        pending.success(
            mapOf(
                "granted" to granted,
                "status" to status,
                "message" to message,
            ),
        )
    }

    private fun shouldShowShizukuRationale(available: Boolean): Boolean {
        if (!available) return false
        return try {
            Shizuku.shouldShowRequestPermissionRationale()
        } catch (e: Throwable) {
            Log.w(TAG, "Failed to check Shizuku rationale: ${e.message}", e)
            false
        }
    }

    private fun getShizukuVersion(available: Boolean): Int {
        return try {
            if (available) Shizuku.getVersion() else -1
        } catch (e: Throwable) {
            Log.w(TAG, "Failed to read Shizuku version: ${e.message}", e)
            -1
        }
    }

    private fun buildShizukuStatusMap(available: Boolean): Map<String, Any> {
        val authorized = available && isShizukuAuthorized()
        return mapOf(
            "available" to available,
            "authorized" to authorized,
            "shouldShowRationale" to shouldShowShizukuRationale(available),
            "version" to getShizukuVersion(available),
        )
    }

    private fun notifyShizukuBinderChanged(available: Boolean) {
        if (disposed) return
        try {
            channel.invokeMethod(
                "onShizukuBinderChanged",
                buildShizukuStatusMap(available),
            )
        } catch (e: Throwable) {
            Log.w(TAG, "Failed to notify Shizuku binder change: ${e.message}")
        }
    }

    private val shizukuPermListener =
        Shizuku.OnRequestPermissionResultListener { requestCode, grantResult ->
            if (requestCode != REQ_SHIZUKU_PERMISSION) return@OnRequestPermissionResultListener
            val granted = grantResult == PackageManager.PERMISSION_GRANTED
            mainHandler.post {
                resolvePendingPerm(
                    granted = granted,
                    status = if (granted) "granted" else "denied",
                    message = if (granted) {
                        "Shizuku permission granted."
                    } else {
                        "Shizuku permission was denied."
                    },
                )
            }
        }

    private val shizukuBinderReceivedListener =
        Shizuku.OnBinderReceivedListener {
            Log.i(TAG, "Shizuku binder received")
            mainHandler.post {
                notifyShizukuBinderChanged(available = isShizukuAvailable())
            }
        }

    private val shizukuBinderDeadListener =
        Shizuku.OnBinderDeadListener {
            Log.i(TAG, "Shizuku binder dead")
            mainHandler.post {
                resolvePendingPerm(
                    granted = false,
                    status = "unavailable",
                    message = "Shizuku disconnected before permission was granted.",
                )
                notifyShizukuBinderChanged(available = false)
            }
        }

    init {
        channel.setMethodCallHandler(this)
        try {
            Shizuku.addRequestPermissionResultListener(shizukuPermListener)
            Shizuku.addBinderReceivedListenerSticky(shizukuBinderReceivedListener)
            Shizuku.addBinderDeadListener(shizukuBinderDeadListener)
        } catch (e: Throwable) {
            Log.w(TAG, "Shizuku init warning: ${e.message}")
        }
    }

    fun dispose(clearChannelHandlers: Boolean = true) {
        disposed = true
        resolvePendingPerm(
            granted = false,
            status = "error",
            message = "Updater closed while waiting for Shizuku permission.",
        )
        if (clearChannelHandlers) {
            channel.setMethodCallHandler(null)
        }
        try {
            Shizuku.removeRequestPermissionResultListener(shizukuPermListener)
            Shizuku.removeBinderReceivedListener(shizukuBinderReceivedListener)
            Shizuku.removeBinderDeadListener(shizukuBinderDeadListener)
        } catch (_: Throwable) {
        }
        executor.shutdownNow()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getShizukuStatus" -> {
                val available = isShizukuAvailable()
                result.success(buildShizukuStatusMap(available))
            }
            "requestShizukuPermission" -> requestShizukuPermission(result)
            "openShizukuApp" -> {
                try {
                    val launchIntent = activity.packageManager.getLaunchIntentForPackage(
                        SHIZUKU_PACKAGE_NAME,
                    )
                    if (launchIntent == null) {
                        Log.w(TAG, "Shizuku app ($SHIZUKU_PACKAGE_NAME) is not installed or has no launch intent")
                        result.success(false)
                        return
                    }
                    launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    activity.startActivity(launchIntent)
                    result.success(true)
                } catch (e: Throwable) {
                    Log.w(TAG, "Failed to open Shizuku app: ${e.message}", e)
                    result.success(false)
                }
            }
            "installApk" -> {
                val apkPath = (call.argument<String>("apkPath") ?: "").trim()
                val preferShizuku = call.argument<Boolean>("preferShizuku") ?: true
                if (apkPath.isEmpty()) {
                    result.success(
                        mapOf(
                            "ok" to false,
                            "method" to "error",
                            "message" to "Missing APK path",
                        ),
                    )
                    return
                }
                executor.execute {
                    val outcome = installApkBlocking(apkPath, preferShizuku)
                    mainHandler.post { result.success(outcome) }
                }
            }
            "openExternalUrl" -> {
                val rawUrl = (call.argument<String>("url") ?: "").trim()
                val uri = Uri.parse(rawUrl)
                val scheme = uri.scheme?.lowercase()
                if (scheme != "http" && scheme != "https") {
                    result.success(false)
                    return
                }
                try {
                    val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    activity.startActivity(intent)
                    result.success(true)
                } catch (_: Throwable) {
                    result.success(false)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun isShizukuAvailable(): Boolean {
        return try {
            Shizuku.pingBinder() && !Shizuku.isPreV11()
        } catch (_: Throwable) {
            false
        }
    }

    private fun isShizukuAuthorized(): Boolean {
        return try {
            Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
        } catch (_: Throwable) {
            false
        }
    }

    private fun requestShizukuPermission(result: MethodChannel.Result) {
        if (!isShizukuAvailable()) {
            result.success(
                mapOf(
                    "granted" to false,
                    "status" to "unavailable",
                    "message" to "Shizuku is not running.",
                ),
            )
            return
        }
        if (isShizukuAuthorized()) {
            result.success(
                mapOf(
                    "granted" to true,
                    "status" to "granted",
                    "message" to "Shizuku permission already granted.",
                ),
            )
            return
        }
        val showRationale = try {
            Shizuku.shouldShowRequestPermissionRationale()
        } catch (e: Throwable) {
            Log.w(TAG, "Failed to check Shizuku shouldShowRequestPermissionRationale: ${e.message}", e)
            false
        }
        if (showRationale) {
            result.success(
                mapOf(
                    "granted" to false,
                    "status" to "rationale_required",
                    "message" to "Shizuku permission was previously denied. Open Shizuku → Authorized applications to allow Kikite.",
                ),
            )
            return
        }
        resolvePendingPerm(
            granted = false,
            status = "error",
            message = "Superseded by a newer Shizuku permission request.",
        )
        pendingPermResult = result
        mainHandler.postDelayed(pendingPermTimeoutRunnable, SHIZUKU_PERM_TIMEOUT_MS)
        try {
            Shizuku.requestPermission(REQ_SHIZUKU_PERMISSION)
        } catch (e: Throwable) {
            Log.w(TAG, "Shizuku.requestPermission failed: ${e.message}", e)
            resolvePendingPerm(
                granted = false,
                status = "error",
                message = e.message ?: "Failed to request Shizuku permission.",
            )
        }
    }

    private fun isAllowedApkLocation(file: File): Boolean {
        val canonical = try {
            file.canonicalFile
        } catch (_: Throwable) {
            return false
        }
        val roots = buildList<File> {
            add(activity.cacheDir)
            add(activity.codeCacheDir)
            add(activity.filesDir)
            activity.externalCacheDir?.let { add(it) }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                add(activity.dataDir)
            }
        }
        return roots.any { root ->
            val rootCanonical = try {
                root.canonicalFile
            } catch (_: Throwable) {
                return@any false
            }
            canonical.path == rootCanonical.path ||
                canonical.path.startsWith(rootCanonical.path + File.separator)
        }
    }

    private fun requestShizukuPermissionBlocking(): Boolean {
        if (!isShizukuAvailable()) return false
        if (isShizukuAuthorized()) return true
        val latch = CountDownLatch(1)
        val granted = AtomicReference(false)
        val listener = Shizuku.OnRequestPermissionResultListener { requestCode, grantResult ->
            if (requestCode == REQ_SHIZUKU_PERMISSION_INLINE) {
                granted.set(grantResult == PackageManager.PERMISSION_GRANTED)
                latch.countDown()
            }
        }
        return try {
            Shizuku.addRequestPermissionResultListener(listener)
            mainHandler.post {
                try {
                    Shizuku.requestPermission(REQ_SHIZUKU_PERMISSION_INLINE)
                } catch (e: Throwable) {
                    Log.w(TAG, "Shizuku inline permission request failed: ${e.message}")
                    latch.countDown()
                }
            }
            latch.await(30, TimeUnit.SECONDS)
            granted.get() || isShizukuAuthorized()
        } catch (_: Throwable) {
            false
        } finally {
            try {
                Shizuku.removeRequestPermissionResultListener(listener)
            } catch (_: Throwable) {
            }
        }
    }

    private fun installApkBlocking(apkPath: String, preferShizuku: Boolean): Map<String, Any> {
        val apkFile = File(apkPath)
        if (!apkFile.isFile || !apkFile.canRead() || !isAllowedApkLocation(apkFile)) {
            return mapOf(
                "ok" to false,
                "method" to "error",
                "message" to "Downloaded APK is missing or outside app storage.",
            )
        }

        if (preferShizuku && isShizukuAvailable()) {
            val authorized = isShizukuAuthorized() || requestShizukuPermissionBlocking()
            if (authorized) {
                val shizukuErr = installViaShizukuBlocking(apkFile)
                if (shizukuErr == null) {
                    return mapOf(
                        "ok" to true,
                        "method" to "shizuku",
                        "message" to "Update installed via Shizuku.",
                    )
                }
                Log.w(TAG, "Shizuku install failed, falling back to PackageInstaller: $shizukuErr")
                // Fall through to standard PackageInstaller if Shizuku fails.
            }
        }

        return installViaPackageInstallerBlocking(apkFile)
    }

    private fun installViaShizukuBlocking(apkFile: File): String? {
        val component = ComponentName(
            activity.packageName,
            ShizukuInstallerService::class.java.name,
        )
        val args = Shizuku.UserServiceArgs(component)
            .daemon(false)
            .processNameSuffix("shizuku_installer")
            .debuggable(false)
            .version(1)

        val latch = CountDownLatch(1)
        val serviceRef = AtomicReference<IShizukuInstallerService?>(null)
        val conn = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
                if (binder != null && binder.pingBinder()) {
                    serviceRef.set(IShizukuInstallerService.Stub.asInterface(binder))
                }
                latch.countDown()
            }

            override fun onServiceDisconnected(name: ComponentName?) {
                serviceRef.set(null)
            }
        }

        return try {
            Shizuku.bindUserService(args, conn)
            if (!latch.await(15, TimeUnit.SECONDS)) {
                return "Timed out waiting for Shizuku installer service"
            }
            val service = serviceRef.get()
                ?: return "Failed to bind Shizuku installer service"
            val pfd = ParcelFileDescriptor.open(apkFile, ParcelFileDescriptor.MODE_READ_ONLY)
            val res = try {
                service.installFromFd(pfd, apkFile.length())
            } finally {
                try {
                    pfd.close()
                } catch (_: Throwable) {
                }
            }
            if (res == "OK") null else (res ?: "Shizuku install failed")
        } catch (e: Throwable) {
            e.message ?: e.javaClass.simpleName
        } finally {
            try {
                Shizuku.unbindUserService(args, conn, true)
            } catch (_: Throwable) {
            }
        }
    }

    private fun installViaPackageInstallerBlocking(apkFile: File): Map<String, Any> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !activity.packageManager.canRequestPackageInstalls()
        ) {
            mainHandler.post {
                try {
                    val intent = Intent(
                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:${activity.packageName}"),
                    ).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    activity.startActivity(intent)
                } catch (_: Throwable) {
                }
            }
            return mapOf(
                "ok" to false,
                "method" to "permission_required",
                "message" to "Allow installing unknown apps for Kikite, then tap Download & Install again.",
            )
        }

        var session: PackageInstaller.Session? = null
        return try {
            val installer = activity.packageManager.packageInstaller
            val params = PackageInstaller.SessionParams(
                PackageInstaller.SessionParams.MODE_FULL_INSTALL,
            ).apply {
                setAppPackageName(activity.packageName)
                setSize(apkFile.length())
            }
            val sessionId = installer.createSession(params)
            session = installer.openSession(sessionId)
            FileInputStream(apkFile).use { input ->
                session.openWrite("kikite-update.apk", 0, apkFile.length()).use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        output.write(buffer, 0, read)
                    }
                    session.fsync(output)
                }
            }

            val callbackIntent = Intent(activity, ApkInstallStatusReceiver::class.java).apply {
                action = ACTION_INSTALL_STATUS
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = PendingIntent.getBroadcast(
                activity,
                sessionId,
                callbackIntent,
                flags,
            )
            session.commit(pendingIntent.intentSender)
            session.close()
            session = null

            mapOf(
                "ok" to true,
                "method" to "package_installer",
                "message" to "Android installer opened.",
            )
        } catch (e: Throwable) {
            try {
                session?.abandon()
            } catch (_: Throwable) {
            }
            mapOf(
                "ok" to false,
                "method" to "error",
                "message" to (e.message ?: "Failed to launch Android installer."),
            )
        }
    }

    companion object {
        private const val TAG = "KikiteUpdater"
        const val CHANNEL_NAME = "kikite/android_updater"
        private const val ACTION_INSTALL_STATUS = "com.pulsar.kikite.ACTION_APK_INSTALL_STATUS"
        private const val SHIZUKU_PACKAGE_NAME = "moe.shizuku.privileged.api"
        private const val REQ_SHIZUKU_PERMISSION = 4109
        private const val REQ_SHIZUKU_PERMISSION_INLINE = 4110
        private const val SHIZUKU_PERM_TIMEOUT_MS = 12_000L
    }
}
