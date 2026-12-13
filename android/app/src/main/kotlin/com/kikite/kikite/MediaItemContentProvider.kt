package com.kikite.kikite

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.net.Uri
import android.os.Bundle
import android.os.ParcelFileDescriptor
import android.util.LruCache
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * Proxies and caches remote album/track cover art and safely exposes local
 * cached cover art files to Android Auto's MediaBrowser client.
 */
class MediaItemContentProvider : ContentProvider() {

    private val memoryCache: LruCache<String, ByteArray> by lazy {
        val maxMemoryKb = (Runtime.getRuntime().maxMemory() / 1024L)
            .toInt()
            .coerceAtLeast(1024)
        val cacheSizeKb = (maxMemoryKb / 8).coerceAtLeast(1024)
        object : LruCache<String, ByteArray>(cacheSizeKb) {
            override fun sizeOf(key: String, value: ByteArray): Int {
                return (value.size / 1024).coerceAtLeast(1)
            }
        }
    }

    private val byteArrayPipeWriter =
        PipeDataWriter<ByteArray> { output, _, _, _, args ->
            if (args == null) return@PipeDataWriter
            try {
                FileOutputStream(output.fileDescriptor).use { stream ->
                    stream.write(args)
                    stream.flush()
                }
            } catch (_: IOException) {
                // Client closed the pipe early; ignore.
            }
        }

    override fun onCreate(): Boolean = true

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

        val remoteUri = uri.buildUpon()
            .scheme(scheme)
            .encodedAuthority(authority)
            .fragment(null)
            .build()
        val cacheKey = remoteUri.toString()

        val bytes = memoryCache.get(cacheKey) ?: fetchRemoteBytes(cacheKey).also { fetched ->
            if (fetched.isNotEmpty() && fetched.size <= MAX_CACHE_ITEM_BYTES) {
                memoryCache.put(cacheKey, fetched)
            }
        }

        return openPipeHelper(uri, MIME_IMAGE_ANY, Bundle.EMPTY, bytes, byteArrayPipeWriter)
    }

    private fun fetchRemoteBytes(urlString: String): ByteArray {
        var connection: HttpURLConnection? = null
        try {
            val url = URL(urlString)
            val protocol = url.protocol.lowercase()
            if (protocol != "http" && protocol != "https") {
                throw FileNotFoundException("Disallowed URL scheme: $protocol")
            }
            connection = (url.openConnection() as? HttpURLConnection)
                ?: throw FileNotFoundException("Failed to open HTTP connection")
            connection.connectTimeout = CONNECT_TIMEOUT_MS
            connection.readTimeout = READ_TIMEOUT_MS
            connection.instanceFollowRedirects = true
            connection.requestMethod = "GET"

            val responseCode = connection.responseCode
            if (responseCode !in 200..299) {
                throw FileNotFoundException("Remote art returned HTTP $responseCode")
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
                return result
            }
        } catch (e: FileNotFoundException) {
            throw e
        } catch (e: Exception) {
            throw FileNotFoundException("Failed to fetch remote art: ${e.message}")
        } finally {
            connection?.disconnect()
        }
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

        val allowedRoots = listOfNotNull(
            ctx.filesDir,
            ctx.cacheDir,
            ctx.getExternalFilesDir(null),
            ctx.externalCacheDir,
        ).mapNotNull { dir ->
            try {
                dir.canonicalFile
            } catch (_: IOException) {
                null
            }
        }

        val targetPath = targetFile.path
        val isWithinAllowedDir = allowedRoots.any { root ->
            val rootPath = root.path
            targetPath == rootPath || targetPath.startsWith(rootPath + File.separator)
        }
        if (!isWithinAllowedDir) {
            throw FileNotFoundException("Local art path outside allowed app directories")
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
        private const val CONNECT_TIMEOUT_MS = 10_000
        private const val READ_TIMEOUT_MS = 10_000
        private const val MAX_CACHE_ITEM_BYTES = 5 * 1024 * 1024
        private const val MAX_DOWNLOAD_BYTES = 16 * 1024 * 1024
    }
}
