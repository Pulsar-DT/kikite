package com.pulsar.kikite

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.net.Uri
import android.os.Build
import android.view.KeyEvent
import android.widget.RemoteViews
import com.ryanheise.audioservice.MediaButtonReceiver
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors
import kotlin.math.max

class KikiteMediaWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        KikiteMediaWidgetUpdater.refreshFromPersistedState(
            context,
            appWidgetManager,
            appWidgetIds,
        )
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val keyCode = when (intent.action) {
            ACTION_PLAY_PAUSE -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            ACTION_NEXT -> KeyEvent.KEYCODE_MEDIA_NEXT
            ACTION_PREVIOUS -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> return
        }
        val downIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
            component = ComponentName(context, MediaButtonReceiver::class.java)
            putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
        }
        val upIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
            component = ComponentName(context, MediaButtonReceiver::class.java)
            putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_UP, keyCode))
        }
        context.sendBroadcast(downIntent)
        context.sendBroadcast(upIntent)
    }

    companion object {
        const val ACTION_PREVIOUS = "com.pulsar.kikite.widget.ACTION_PREVIOUS"
        const val ACTION_PLAY_PAUSE = "com.pulsar.kikite.widget.ACTION_PLAY_PAUSE"
        const val ACTION_NEXT = "com.pulsar.kikite.widget.ACTION_NEXT"
    }
}

object KikiteMediaWidgetUpdater {
    private const val PREFS_NAME = "kikite_media_widget"
    private const val KEY_HAS_TRACK = "has_track"
    private const val KEY_TITLE = "title"
    private const val KEY_ARTIST = "artist"
    private const val KEY_ALBUM = "album"
    private const val KEY_PLAYING = "playing"
    private const val KEY_ART_URI = "art_uri"

    private const val REQ_LAUNCH = 100
    private const val REQ_PREV = 101
    private const val REQ_PLAY_PAUSE = 102
    private const val REQ_NEXT = 103

    private const val MAX_ART_PX = 256

    private val executor = Executors.newSingleThreadExecutor()

    @Volatile
    private var cachedArtUri: String? = null

    @Volatile
    private var cachedArtBitmap: Bitmap? = null

    fun updateState(
        context: Context,
        hasTrack: Boolean,
        title: String,
        artist: String,
        album: String,
        playing: Boolean,
        artUri: String?,
    ) {
        val appContext = context.applicationContext
        val normalizedArt = artUri?.trim()?.takeIf { it.isNotEmpty() }
        appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_HAS_TRACK, hasTrack)
            .putString(KEY_TITLE, title)
            .putString(KEY_ARTIST, artist)
            .putString(KEY_ALBUM, album)
            .putBoolean(KEY_PLAYING, playing)
            .putString(KEY_ART_URI, normalizedArt ?: "")
            .apply()

        val manager = AppWidgetManager.getInstance(appContext)
        val ids = manager.getAppWidgetIds(
            ComponentName(appContext, KikiteMediaWidgetProvider::class.java),
        )
        if (ids.isEmpty()) return

        if (normalizedArt == null) {
            cachedArtUri = null
            cachedArtBitmap = null
            pushToWidgets(appContext, manager, ids)
            return
        }

        if (normalizedArt == cachedArtUri && cachedArtBitmap != null) {
            pushToWidgets(appContext, manager, ids)
            return
        }

        // Push text/controls immediately, then decode artwork off the UI thread.
        pushToWidgets(appContext, manager, ids)
        executor.execute {
            val decoded = decodeArtBitmap(appContext, normalizedArt)
            if (decoded != null) {
                cachedArtUri = normalizedArt
                cachedArtBitmap = decoded
                val currentIds = manager.getAppWidgetIds(
                    ComponentName(appContext, KikiteMediaWidgetProvider::class.java),
                )
                if (currentIds.isNotEmpty()) {
                    pushToWidgets(appContext, manager, currentIds)
                }
            }
        }
    }

    fun refreshFromPersistedState(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        if (appWidgetIds.isEmpty()) return
        val appContext = context.applicationContext
        pushToWidgets(appContext, appWidgetManager, appWidgetIds)

        val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val hasTrack = prefs.getBoolean(KEY_HAS_TRACK, false)
        val artUri = prefs.getString(KEY_ART_URI, "")?.trim().orEmpty()
        if (!hasTrack || artUri.isEmpty()) return
        if (cachedArtBitmap != null && cachedArtUri == artUri) return

        executor.execute {
            val decoded = decodeArtBitmap(appContext, artUri)
            if (decoded != null) {
                cachedArtUri = artUri
                cachedArtBitmap = decoded
                val currentIds = appWidgetManager.getAppWidgetIds(
                    ComponentName(appContext, KikiteMediaWidgetProvider::class.java),
                )
                if (currentIds.isNotEmpty()) {
                    pushToWidgets(appContext, appWidgetManager, currentIds)
                }
            }
        }
    }

    fun pushToWidgets(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        if (appWidgetIds.isEmpty()) return
        val appContext = context.applicationContext
        val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val hasTrack = prefs.getBoolean(KEY_HAS_TRACK, false)
        val rawTitle = prefs.getString(KEY_TITLE, "")?.trim().orEmpty()
        val rawArtist = prefs.getString(KEY_ARTIST, "")?.trim().orEmpty()
        val playing = prefs.getBoolean(KEY_PLAYING, false)
        val artUri = prefs.getString(KEY_ART_URI, "")?.trim().orEmpty()

        val title = if (hasTrack && rawTitle.isNotEmpty()) {
            rawTitle
        } else {
            appContext.getString(R.string.widget_default_title)
        }
        val subtitle = if (hasTrack && rawArtist.isNotEmpty()) {
            rawArtist
        } else {
            appContext.getString(R.string.widget_default_subtitle)
        }

        val artBitmap = if (hasTrack && artUri.isNotEmpty() && artUri == cachedArtUri) {
            cachedArtBitmap
        } else {
            null
        }

        val views = RemoteViews(appContext.packageName, R.layout.widget_now_playing).apply {
            setTextViewText(R.id.widget_title, title)
            setTextViewText(R.id.widget_artist, subtitle)
            setImageViewResource(
                R.id.widget_btn_play_pause,
                if (playing) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
            )
            if (artBitmap != null) {
                setImageViewBitmap(R.id.widget_art, artBitmap)
            } else {
                setImageViewResource(R.id.widget_art, R.drawable.ic_stat_kikite)
            }

            setOnClickPendingIntent(R.id.widget_root, launchAppPendingIntent(appContext))
            setOnClickPendingIntent(
                R.id.widget_btn_prev,
                actionBroadcastPendingIntent(
                    appContext,
                    KikiteMediaWidgetProvider.ACTION_PREVIOUS,
                    REQ_PREV,
                ),
            )
            setOnClickPendingIntent(
                R.id.widget_btn_play_pause,
                actionBroadcastPendingIntent(
                    appContext,
                    KikiteMediaWidgetProvider.ACTION_PLAY_PAUSE,
                    REQ_PLAY_PAUSE,
                ),
            )
            setOnClickPendingIntent(
                R.id.widget_btn_next,
                actionBroadcastPendingIntent(
                    appContext,
                    KikiteMediaWidgetProvider.ACTION_NEXT,
                    REQ_NEXT,
                ),
            )
        }

        appWidgetManager.updateAppWidget(appWidgetIds, views)
    }

    private fun launchAppPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getActivity(context, REQ_LAUNCH, intent, flags)
    }

    private fun actionBroadcastPendingIntent(
        context: Context,
        action: String,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, KikiteMediaWidgetProvider::class.java).apply {
            this.action = action
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, requestCode, intent, flags)
    }

    private fun decodeArtBitmap(context: Context, rawUri: String): Bitmap? {
        return try {
            val bytes: ByteArray? = when {
                rawUri.startsWith("content://") -> {
                    context.contentResolver.openInputStream(Uri.parse(rawUri))?.use { it.readBytes() }
                }
                rawUri.startsWith("file://") -> {
                    val filePath = Uri.parse(rawUri).path
                    if (!filePath.isNullOrEmpty()) {
                        val file = File(filePath)
                        if (file.exists()) file.readBytes() else null
                    } else {
                        null
                    }
                }
                rawUri.startsWith("http://") || rawUri.startsWith("https://") -> {
                    val conn = (URL(rawUri).openConnection() as? HttpURLConnection)?.apply {
                        connectTimeout = 4000
                        readTimeout = 4000
                        instanceFollowRedirects = true
                    }
                    try {
                        if (conn != null && conn.responseCode in 200..299) {
                            conn.inputStream.use { it.readBytes() }
                        } else {
                            null
                        }
                    } finally {
                        conn?.disconnect()
                    }
                }
                else -> {
                    val file = File(rawUri)
                    if (file.exists()) file.readBytes() else null
                }
            }
            if (bytes == null || bytes.isEmpty()) return null

            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            val maxDim = max(bounds.outWidth, bounds.outHeight)
            var sampleSize = 1
            while (maxDim / sampleSize > MAX_ART_PX * 2) {
                sampleSize *= 2
            }
            val opts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            val decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts) ?: return null
            val scaled = Bitmap.createScaledBitmap(decoded, MAX_ART_PX, MAX_ART_PX, true)
            if (scaled !== decoded) {
                decoded.recycle()
            }
            roundBitmapCorners(scaled, 28f)
        } catch (_: Throwable) {
            null
        }
    }

    private fun roundBitmapCorners(source: Bitmap, radiusPx: Float): Bitmap {
        val output = Bitmap.createBitmap(source.width, source.height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        val rect = Rect(0, 0, source.width, source.height)
        val rectF = RectF(rect)
        canvas.drawARGB(0, 0, 0, 0)
        canvas.drawRoundRect(rectF, radiusPx, radiusPx, paint)
        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        canvas.drawBitmap(source, rect, rect, paint)
        source.recycle()
        return output
    }
}
