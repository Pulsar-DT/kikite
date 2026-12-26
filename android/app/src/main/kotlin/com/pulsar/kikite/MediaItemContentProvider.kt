package com.pulsar.kikite

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.net.Uri
import android.os.Bundle
import android.os.ParcelFileDescriptor
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.InetAddress
import java.net.URL
import java.security.MessageDigest
import java.util.Collections
import java.util.concurrent.Callable
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutionException
import java.util.concurrent.ExecutorService
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.Semaphore
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Proxies and caches remote album/track cover art and safely exposes local
 * cached cover art files to Android Auto's MediaBrowser client.
 */
class MediaItemContentProvider : ContentProvider() {

    private val inFlightFetches = ConcurrentHashMap<String, Any>()

    override fun onCreate(): Boolean {
        hydrateAllowedOrigins(context?.applicationContext)
        return true
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        if (mode != "r") {
            throw SecurityException("MediaItemContentProvider is read-only (mode=$mode)")
        }
        val encodedFragment = uri.encodedFragment
        if (!encodedFragment.isNullOrEmpty()) {
            return openRemoteArt(uri)
        }
        return openLocalArt(uri)
    }

    private fun openRemoteArt(uri: Uri): ParcelFileDescriptor {
        val rawOrigin = uri.fragment ?: uri.encodedFragment
            ?: throw FileNotFoundException("Missing remote art origin fragment")
        val origin = Uri.parse(rawOrigin)
        val scheme = origin.scheme?.lowercase()
        if (scheme != "http" && scheme != "https") {
            throw FileNotFoundException("Unsupported remote art scheme: $scheme")
        }
        val authority = origin.encodedAuthority
        if (authority.isNullOrEmpty()) {
            throw FileNotFoundException("Missing remote art authority")
        }
        val host = origin.host?.lowercase()
        if (host.isNullOrEmpty()) {
            throw FileNotFoundException("Missing remote art host")
        }

        val normalizedOrigin = "$scheme://${authority.lowercase()}"
        if (!hydratedFromPrefs.get() || allowedOrigins.isEmpty()) {
            hydrateAllowedOrigins(context?.applicationContext)
        }
        if (!allowedOrigins.contains(normalizedOrigin)) {
            throw SecurityException("Remote art origin not allowed: $normalizedOrigin")
        }

        val remoteUri = uri.buildUpon()
            .scheme(scheme)
            .encodedAuthority(authority)
            .fragment(null)
            .build()
        val path = remoteUri.path ?: ""
        if (!isAllowedRemoteArtPath(path, true)) {
            throw SecurityException("Disallowed remote art path")
        }
        val cacheKey = remoteUri.toString()

        // Prefer a real disk-cached file descriptor over openPipeHelper():
        // Linux pipes have a 64 KB buffer and rely on AsyncTask writer threads,
        // which can deadlock/exhaust threads if a reader (e.g. AudioService's
        // BitmapFactory.decodeFileDescriptor) stops reading early or leaks the FD.
        val cachedFile = resolveOrFetchDiskCachedArt(cacheKey)
        return ParcelFileDescriptor.open(cachedFile, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    private fun resolveOrFetchDiskCachedArt(cacheKey: String): File {
        val cacheDir = resolveRemoteArtCacheDir()
            ?: throw FileNotFoundException("Cache directory unavailable for remote art")
        val targetFile = File(cacheDir, "remote_${sha256Hex(cacheKey)}.img")
        if (targetFile.isFile && targetFile.length() > 0L) {
            runCatching { targetFile.setLastModified(System.currentTimeMillis()) }
            return targetFile
        }

        // Deduplicate concurrent fetches for the same artwork URL and execute
        // network I/O on a bounded dedicated executor with a concurrency cap
        // and strict per-request timeout so Binder threads cannot starve/ANR.
        val acquired = try {
            remoteFetchPermits.tryAcquire(PERMIT_ACQUIRE_TIMEOUT_MS, TimeUnit.MILLISECONDS)
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
            throw FileNotFoundException("Interrupted waiting for remote art fetch slot")
        }
        if (!acquired) {
            throw FileNotFoundException("Too many concurrent remote art fetches")
        }

        val permitReleased = AtomicBoolean(false)
        val releasePermitOnce = {
            if (permitReleased.compareAndSet(false, true)) {
                remoteFetchPermits.release()
            }
        }
        val taskStarted = AtomicBoolean(false)

        val future = try {
            remoteFetchExecutor.submit(
                Callable<File> {
                    if (!taskStarted.compareAndSet(false, true)) {
                        releasePermitOnce()
                        throw FileNotFoundException("Remote art fetch cancelled before start")
                    }
                    try {
                        val keyLock = inFlightFetches.computeIfAbsent(cacheKey) { Any() }
                        try {
                            synchronized(keyLock) {
                                if (targetFile.isFile && targetFile.length() > 0L) {
                                    runCatching { targetFile.setLastModified(System.currentTimeMillis()) }
                                    return@Callable targetFile
                                }
                                val bytes = fetchRemoteBytes(cacheKey)
                                writeFileAtomically(cacheDir, targetFile, bytes)
                                pruneRemoteArtCacheIfNeeded(cacheDir)
                                targetFile
                            }
                        } finally {
                            inFlightFetches.remove(cacheKey, keyLock)
                        }
                    } finally {
                        releasePermitOnce()
                    }
                },
            )
        } catch (e: RejectedExecutionException) {
            releasePermitOnce()
            throw FileNotFoundException("Remote art executor saturated: ${e.message}")
        }

        return try {
            future.get(REMOTE_FETCH_TIMEOUT_MS, TimeUnit.MILLISECONDS)
        } catch (_: TimeoutException) {
            future.cancel(true)
            if (taskStarted.compareAndSet(false, true)) {
                releasePermitOnce()
            }
            throw FileNotFoundException("Timed out fetching remote art")
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
            future.cancel(true)
            if (taskStarted.compareAndSet(false, true)) {
                releasePermitOnce()
            }
            throw FileNotFoundException("Interrupted fetching remote art")
        } catch (e: ExecutionException) {
            when (val cause = e.cause) {
                is FileNotFoundException -> throw cause
                is SecurityException -> throw cause
                else -> throw FileNotFoundException("Failed to fetch remote art: ${cause?.message}")
            }
        }
    }

    private fun resolveRemoteArtCacheDir(): File? {
        val ctx = context?.applicationContext ?: context ?: return null
        val base = ctx.cacheDir ?: ctx.externalCacheDir ?: return null
        val dir = File(base, COVER_CACHE_DIR_NAME)
        if (!dir.exists() && !dir.mkdirs() && !dir.isDirectory) {
            return null
        }
        return dir
    }

    private fun writeFileAtomically(cacheDir: File, targetFile: File, bytes: ByteArray) {
        val tempFile = File.createTempFile("remote_art_", ".tmp", cacheDir)
        try {
            FileOutputStream(tempFile).use { out ->
                out.write(bytes)
                out.flush()
            }
            if (!tempFile.renameTo(targetFile)) {
                // Fallback copy if rename across mount/race failed.
                FileOutputStream(targetFile).use { out ->
                    out.write(bytes)
                    out.flush()
                }
                tempFile.delete()
            }
        } catch (e: IOException) {
            tempFile.delete()
            throw FileNotFoundException("Failed to cache remote art: ${e.message}")
        }
    }

    private fun pruneRemoteArtCacheIfNeeded(cacheDir: File) {
        try {
            val files = cacheDir.listFiles { f ->
                f.isFile && f.name.startsWith("remote_") && f.name.endsWith(".img")
            } ?: return
            var totalBytes = files.sumOf { it.length() }
            if (files.size <= MAX_DISK_CACHE_FILES && totalBytes <= MAX_DISK_CACHE_BYTES) {
                return
            }
            files.sortBy { it.lastModified() }
            var remaining = files.size
            for (f in files) {
                if (remaining <= MAX_DISK_CACHE_FILES && totalBytes <= MAX_DISK_CACHE_BYTES) {
                    break
                }
                val len = f.length()
                if (f.delete()) {
                    remaining--
                    totalBytes -= len
                }
            }
        } catch (_: Throwable) {
            // Best-effort LRU cleanup.
        }
    }

    private fun sha256Hex(input: String): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(input.toByteArray(Charsets.UTF_8))
        val sb = StringBuilder(digest.size * 2)
        for (b in digest) {
            val v = b.toInt() and 0xFF
            sb.append(HEX_CHARS[v ushr 4])
            sb.append(HEX_CHARS[v and 0x0F])
        }
        return sb.toString()
    }

    private fun isAllowedRemoteArtPath(path: String, isRegisteredOrigin: Boolean): Boolean {
        if (path.isEmpty() || path.contains("..")) return false
        val lower = path.lowercase()
        if (lower.contains("/rest/getcoverart") ||
            lower.contains("/rest/publiccover") ||
            lower.contains("/share/")
        ) {
            return true
        }
        if (isRegisteredOrigin) {
            val dotIdx = lower.lastIndexOf('.')
            if (dotIdx > 0 && dotIdx < lower.length - 1) {
                val ext = lower.substring(dotIdx + 1)
                if (ext in ALLOWED_ART_EXTENSIONS) return true
            }
        }
        return false
    }

    private fun validateRemoteHost(host: String) {
        if (host.isEmpty()) {
            throw SecurityException("Empty remote art host")
        }
        val addresses = try {
            InetAddress.getAllByName(host)
        } catch (e: Exception) {
            throw FileNotFoundException("Failed to resolve remote art host: ${e.message}")
        }
        if (addresses.isEmpty()) {
            throw FileNotFoundException("No addresses resolved for remote art host")
        }
        for (addr in addresses) {
            if (addr.isLinkLocalAddress || addr.isAnyLocalAddress || addr.isMulticastAddress) {
                throw SecurityException("Disallowed remote art address")
            }
        }
    }

    private fun fetchRemoteBytes(urlString: String): ByteArray {
        var currentUrlString = urlString
        var redirects = 0
        while (true) {
            var connection: HttpURLConnection? = null
            try {
                val url = URL(currentUrlString)
                val protocol = url.protocol.lowercase()
                if (protocol != "http" && protocol != "https") {
                    throw SecurityException("Disallowed URL scheme: $protocol")
                }
                validateRemoteHost(url.host)

                connection = (url.openConnection() as? HttpURLConnection)
                    ?: throw FileNotFoundException("Failed to open HTTP connection")
                connection.connectTimeout = CONNECT_TIMEOUT_MS
                connection.readTimeout = READ_TIMEOUT_MS
                connection.instanceFollowRedirects = false
                connection.requestMethod = "GET"

                val responseCode = connection.responseCode
                if (responseCode in 300..399) {
                    if (redirects >= MAX_REDIRECTS) {
                        throw FileNotFoundException("Too many redirects fetching remote art")
                    }
                    val location = connection.getHeaderField("Location")
                        ?: throw FileNotFoundException("Redirect missing Location header")
                    val nextUrl = URL(url, location)
                    val nextProtocol = nextUrl.protocol.lowercase()
                    if (nextProtocol != "http" && nextProtocol != "https") {
                        throw SecurityException("Disallowed redirect scheme: $nextProtocol")
                    }
                    currentUrlString = nextUrl.toString()
                    redirects++
                    continue
                }
                if (responseCode !in 200..299) {
                    throw FileNotFoundException("Remote art returned HTTP $responseCode")
                }

                val contentType = connection.contentType?.lowercase()?.substringBefore(';')?.trim()
                if (!contentType.isNullOrEmpty() &&
                    !contentType.startsWith("image/") &&
                    contentType != "application/octet-stream"
                ) {
                    throw SecurityException("Disallowed remote art content type: $contentType")
                }

                connection.inputStream.use { input ->
                    val out = ByteArrayOutputStream()
                    val buffer = ByteArray(8192)
                    var total = 0
                    while (true) {
                        val read = input.read(buffer)
                        if (read == -1) break
                        total += read
                        if (total > MAX_DOWNLOAD_BYTES) {
                            throw FileNotFoundException("Remote art exceeds maximum allowed size")
                        }
                        out.write(buffer, 0, read)
                    }
                    val result = out.toByteArray()
                    if (result.isEmpty()) {
                        throw FileNotFoundException("Remote art response was empty")
                    }
                    if (!hasImageMagicBytes(result)) {
                        throw SecurityException("Remote art response is not a valid image")
                    }
                    return result
                }
            } catch (e: FileNotFoundException) {
                throw e
            } catch (e: SecurityException) {
                throw e
            } catch (e: Exception) {
                throw FileNotFoundException("Failed to fetch remote art: ${e.message}")
            } finally {
                connection?.disconnect()
            }
        }
    }

    private fun hasImageMagicBytes(bytes: ByteArray): Boolean {
        if (bytes.size < 4) return false
        val b0 = bytes[0].toInt() and 0xFF
        val b1 = bytes[1].toInt() and 0xFF
        val b2 = bytes[2].toInt() and 0xFF
        val b3 = bytes[3].toInt() and 0xFF
        // JPEG: FF D8 FF
        if (b0 == 0xFF && b1 == 0xD8 && b2 == 0xFF) return true
        // PNG: 89 50 4E 47
        if (b0 == 0x89 && b1 == 0x50 && b2 == 0x4E && b3 == 0x47) return true
        // GIF: GIF8
        if (b0 == 0x47 && b1 == 0x49 && b2 == 0x46 && b3 == 0x38) return true
        // BMP: BM
        if (b0 == 0x42 && b1 == 0x4D) return true
        // WebP: RIFF....WEBP
        if (bytes.size >= 12 &&
            b0 == 0x52 && b1 == 0x49 && b2 == 0x46 && b3 == 0x46 &&
            (bytes[8].toInt() and 0xFF) == 0x57 &&
            (bytes[9].toInt() and 0xFF) == 0x45 &&
            (bytes[10].toInt() and 0xFF) == 0x42 &&
            (bytes[11].toInt() and 0xFF) == 0x50
        ) {
            return true
        }
        // AVIF/HEIF: ....ftyp
        if (bytes.size >= 12 &&
            (bytes[4].toInt() and 0xFF) == 0x66 &&
            (bytes[5].toInt() and 0xFF) == 0x74 &&
            (bytes[6].toInt() and 0xFF) == 0x79 &&
            (bytes[7].toInt() and 0xFF) == 0x70
        ) {
            return true
        }
        return false
    }

    private fun openLocalArt(uri: Uri): ParcelFileDescriptor {
        val rawPath = uri.path
        if (rawPath.isNullOrEmpty()) {
            throw FileNotFoundException("Missing local art path")
        }
        val ctx = context ?: throw FileNotFoundException("ContentProvider context unavailable")

        val targetFile = try {
            File(rawPath).canonicalFile
        } catch (e: IOException) {
            throw FileNotFoundException("Invalid local art path: ${e.message}")
        }

        val extension = targetFile.extension.lowercase()
        if (extension !in ALLOWED_ART_EXTENSIONS) {
            throw SecurityException("Local art file extension not allowed")
        }

        val coverCacheRoots = listOfNotNull(
            ctx.cacheDir?.let { File(it, COVER_CACHE_DIR_NAME) },
            ctx.externalCacheDir?.let { File(it, COVER_CACHE_DIR_NAME) },
        ).mapNotNull { dir ->
            try {
                dir.canonicalFile
            } catch (_: IOException) {
                null
            }
        }

        val downloadsRoots = listOfNotNull(
            ctx.filesDir?.let { File(it, DOWNLOADS_DIR_NAME) },
            ctx.getExternalFilesDir(null)?.let { File(it, DOWNLOADS_DIR_NAME) },
        ).mapNotNull { dir ->
            try {
                dir.canonicalFile
            } catch (_: IOException) {
                null
            }
        }

        val targetPath = targetFile.path
        val inCoverCache = coverCacheRoots.any { root ->
            targetPath.startsWith(root.path + File.separator)
        }
        val inDownloadCovers = targetFile.parentFile?.name == DOWNLOAD_COVERS_SUBDIR &&
            downloadsRoots.any { root ->
                targetPath.startsWith(root.path + File.separator)
            }

        if (!inCoverCache && !inDownloadCovers) {
            throw SecurityException("Local art path outside dedicated cover art directories")
        }
        if (!targetFile.exists() || !targetFile.isFile) {
            throw FileNotFoundException("Local art file not found")
        }

        return ParcelFileDescriptor.open(targetFile, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor? = null

    override fun getType(uri: Uri): String = MIME_IMAGE_ANY

    override fun insert(uri: Uri, values: ContentValues?): Uri? = null

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0

    companion object {
        private const val MIME_IMAGE_ANY = "image/*"
        private const val CONNECT_TIMEOUT_MS = 4_000
        private const val READ_TIMEOUT_MS = 5_000
        private const val MAX_CONCURRENT_REMOTE_FETCHES = 4
        private const val PERMIT_ACQUIRE_TIMEOUT_MS = 1_500L
        private const val REMOTE_FETCH_TIMEOUT_MS = 8_000L
        private const val MAX_DISK_CACHE_FILES = 150
        private const val MAX_DISK_CACHE_BYTES = 32L * 1024L * 1024L
        private const val MAX_DOWNLOAD_BYTES = 16 * 1024 * 1024
        private const val MAX_REDIRECTS = 3
        private const val HEX_CHARS = "0123456789abcdef"
        private const val COVER_CACHE_DIR_NAME = "kikite_cover_cache"
        private const val DOWNLOADS_DIR_NAME = "kikite_downloads"
        private const val DOWNLOAD_COVERS_SUBDIR = "covers"

        private const val PREFS_NAME = "kikite_media_art_prefs"
        private const val KEY_ALLOWED_ORIGINS = "allowed_origins"

        private val remoteFetchPermits = Semaphore(MAX_CONCURRENT_REMOTE_FETCHES, true)
        private val remoteFetchExecutor: ExecutorService = ThreadPoolExecutor(
            MAX_CONCURRENT_REMOTE_FETCHES,
            MAX_CONCURRENT_REMOTE_FETCHES,
            30L,
            TimeUnit.SECONDS,
            LinkedBlockingQueue<Runnable>(32),
            { r ->
                Thread(r, "KikiteRemoteArtIO").apply {
                    isDaemon = true
                }
            },
            ThreadPoolExecutor.AbortPolicy(),
        ).apply {
            allowCoreThreadTimeOut(true)
        }

        private val ALLOWED_ART_EXTENSIONS = setOf(
            "jpg",
            "jpeg",
            "png",
            "webp",
            "gif",
            "bmp",
            "img",
        )

        private val originsLock = Any()

        @Volatile
        private var allowedOrigins: Set<String> = emptySet()
        private val hydratedFromPrefs = AtomicBoolean(false)

        private fun hydrateAllowedOrigins(appContext: Context?) {
            val ctx = appContext?.applicationContext ?: return
            if (!hydratedFromPrefs.compareAndSet(false, true)) return
            try {
                val prefs = ctx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val stored = prefs.getStringSet(KEY_ALLOWED_ORIGINS, null) ?: return
                val hydrated = LinkedHashSet<String>()
                for (raw in stored) {
                    normalizeOrigin(raw)?.let { hydrated.add(it) }
                }
                if (hydrated.isNotEmpty()) {
                    synchronized(originsLock) {
                        val merged = LinkedHashSet<String>(allowedOrigins)
                        merged.addAll(hydrated)
                        allowedOrigins = Collections.unmodifiableSet(merged)
                    }
                }
            } catch (_: Throwable) {
                hydratedFromPrefs.set(false)
            }
        }

        /**
         * Registers normalized `scheme://authority` origins allowed for remote artwork fetches.
         * Persists to [SharedPreferences] so headless Android Auto cold starts can serve
         * remote cover art before [MainActivity] runs.
         * Fails closed: only registered origins are permitted by [openRemoteArt].
         */
        fun setAllowedOrigins(context: Context, origins: Collection<String>) {
            val normalized = LinkedHashSet<String>()
            for (raw in origins) {
                normalizeOrigin(raw)?.let { normalized.add(it) }
            }
            synchronized(originsLock) {
                allowedOrigins = Collections.unmodifiableSet(normalized)
            }
            hydratedFromPrefs.set(true)
            try {
                val appCtx = context.applicationContext ?: context
                appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit()
                    .putStringSet(KEY_ALLOWED_ORIGINS, HashSet(normalized))
                    .apply()
            } catch (_: Throwable) {
                // Best-effort persistence; in-memory set is already updated.
            }
        }

        fun registerAllowedOrigin(origin: String) {
            normalizeOrigin(origin)?.let { norm ->
                synchronized(originsLock) {
                    if (!allowedOrigins.contains(norm)) {
                        val updated = LinkedHashSet<String>(allowedOrigins.size + 1)
                        updated.addAll(allowedOrigins)
                        updated.add(norm)
                        allowedOrigins = Collections.unmodifiableSet(updated)
                    }
                }
            }
        }

        private fun normalizeOrigin(raw: String): String? {
            val parsed = Uri.parse(raw.trim())
            val scheme = parsed.scheme?.lowercase() ?: return null
            if (scheme != "http" && scheme != "https") return null
            val authority = parsed.encodedAuthority?.lowercase() ?: return null
            if (authority.isEmpty()) return null
            return "$scheme://$authority"
        }
    }
}
