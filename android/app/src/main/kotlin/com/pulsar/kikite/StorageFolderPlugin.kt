package com.pulsar.kikite

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.util.concurrent.Executors

class StorageFolderPlugin(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "kikite/storage"
        private const val REQ_PICK_FOLDER = 4103
    }

    private val channel = MethodChannel(messenger, CHANNEL_NAME)
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPickResult: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    fun dispose(clearChannelHandlers: Boolean = true) {
        pendingPickResult?.success(null)
        pendingPickResult = null
        if (clearChannelHandlers) {
            channel.setMethodCallHandler(null)
        }
        ioExecutor.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickFolder" -> handlePickFolder(result)
            "writeFileFromTemp" -> {
                val treeUri = call.argument<String>("treeUri")
                val relativePath = call.argument<String>("relativePath")
                val tempFilePath = call.argument<String>("tempFilePath")
                if (treeUri.isNullOrBlank() || relativePath.isNullOrBlank() || tempFilePath.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "treeUri, relativePath, and tempFilePath are required", null)
                    return
                }
                ioExecutor.execute {
                    try {
                        val docUri = writeFileFromTemp(treeUri, relativePath, tempFilePath)
                        mainHandler.post { result.success(docUri) }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("WRITE_FAILED", e.message ?: e.toString(), null)
                        }
                    }
                }
            }
            "deleteUri" -> {
                val uri = call.argument<String>("uri")
                if (uri.isNullOrBlank()) {
                    result.success(false)
                    return
                }
                ioExecutor.execute {
                    val deleted = deleteUri(uri)
                    mainHandler.post { result.success(deleted) }
                }
            }
            "existsUri" -> {
                val uri = call.argument<String>("uri")
                if (uri.isNullOrBlank()) {
                    result.success(false)
                    return
                }
                ioExecutor.execute {
                    val exists = existsUri(uri)
                    mainHandler.post { result.success(exists) }
                }
            }
            "getTreeSize" -> {
                val treeUri = call.argument<String>("treeUri")
                if (treeUri.isNullOrBlank()) {
                    result.success(0L)
                    return
                }
                ioExecutor.execute {
                    val size = getTreeSize(treeUri)
                    mainHandler.post { result.success(size) }
                }
            }
            "clearTree" -> {
                val treeUri = call.argument<String>("treeUri")
                if (treeUri.isNullOrBlank()) {
                    result.success(false)
                    return
                }
                ioExecutor.execute {
                    val cleared = clearTree(treeUri)
                    mainHandler.post { result.success(cleared) }
                }
            }
            "copyUriToTemp" -> {
                val uri = call.argument<String>("uri")
                val fileExtension = call.argument<String>("fileExtension")
                if (uri.isNullOrBlank()) {
                    result.success(null)
                    return
                }
                ioExecutor.execute {
                    val path = copyUriToTemp(uri, fileExtension)
                    mainHandler.post { result.success(path) }
                }
            }
            "listFilesInTree" -> {
                val treeUri = call.argument<String>("treeUri")
                if (treeUri.isNullOrBlank()) {
                    result.success(emptyList<Map<String, Any?>>())
                    return
                }
                ioExecutor.execute {
                    try {
                        val files = listFilesInTree(treeUri)
                        mainHandler.post { result.success(files) }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("LIST_FAILED", e.message ?: e.toString(), null)
                        }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun handlePickFolder(result: MethodChannel.Result) {
        pendingPickResult?.success(null)
        pendingPickResult = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                        Intent.FLAG_GRANT_PREFIX_URI_PERMISSION,
                )
            }
            @Suppress("DEPRECATION")
            activity.startActivityForResult(intent, REQ_PICK_FOLDER)
        } catch (e: Exception) {
            pendingPickResult = null
            result.error("PICK_FAILED", e.message ?: "Unable to launch folder picker", null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQ_PICK_FOLDER) return false
        val pending = pendingPickResult ?: return true
        pendingPickResult = null

        val treeUri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (treeUri == null) {
            pending.success(null)
            return true
        }

        val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
        try {
            activity.contentResolver.takePersistableUriPermission(treeUri, flags)
        } catch (e: SecurityException) {
            pending.error("PERMISSION_DENIED", e.message ?: "Failed to persist folder permission", null)
            return true
        }

        val label = resolveTreeLabel(treeUri)
        pending.success(
            mapOf(
                "uri" to treeUri.toString(),
                "label" to label,
            ),
        )
        return true
    }

    private fun resolveTreeLabel(treeUri: Uri): String {
        val resolver = activity.contentResolver
        try {
            val docId = DocumentsContract.getTreeDocumentId(treeUri)
            val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
            resolver.query(
                docUri,
                arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val name = cursor.getString(0)
                    if (!name.isNullOrBlank()) return name
                }
            }
            if (!docId.isNullOrBlank()) {
                val afterColon = docId.substringAfter(':', docId)
                if (afterColon.isNotBlank()) return afterColon
            }
        } catch (_: Exception) {
            // Fall back to URI string below.
        }
        return treeUri.lastPathSegment ?: treeUri.toString()
    }

    private fun writeFileFromTemp(
        treeUriStr: String,
        relativePath: String,
        tempFilePath: String,
    ): String {
        val resolver = activity.contentResolver
        val treeUri = Uri.parse(treeUriStr)
        val tempFile = File(tempFilePath)
        if (!tempFile.exists()) {
            throw IllegalStateException("Temp file does not exist: $tempFilePath")
        }

        val segments = relativePath
            .replace('\\', '/')
            .split('/')
            .map { it.trim() }
            .filter { it.isNotEmpty() && it != "." && it != ".." }
        if (segments.isEmpty()) {
            throw IllegalArgumentException("Invalid relativePath: $relativePath")
        }

        var parentDocId = DocumentsContract.getTreeDocumentId(treeUri)
        for (i in 0 until segments.size - 1) {
            parentDocId = findOrCreateDirectory(resolver, treeUri, parentDocId, segments[i])
        }

        val fileName = segments.last()
        val existingDocId = findChildDocumentId(resolver, treeUri, parentDocId, fileName)
        if (existingDocId != null) {
            val existingUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, existingDocId)
            try {
                DocumentsContract.deleteDocument(resolver, existingUri)
            } catch (_: Exception) {
                // Best effort delete before re-creating.
            }
        }

        val ext = fileName.substringAfterLast('.', "").lowercase()
        val mimeType = if (ext.isNotEmpty()) {
            MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "application/octet-stream"
        } else {
            "application/octet-stream"
        }

        val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)
        val createdUri = DocumentsContract.createDocument(resolver, parentUri, mimeType, fileName)
            ?: throw IllegalStateException("Failed to create SAF document for $fileName")

        resolver.openOutputStream(createdUri, "w")?.use { output ->
            FileInputStream(tempFile).use { input ->
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val read = input.read(buffer)
                    if (read <= 0) break
                    output.write(buffer, 0, read)
                }
                output.flush()
            }
        } ?: throw IllegalStateException("Failed to open SAF output stream for $createdUri")

        return createdUri.toString()
    }

    private fun findOrCreateDirectory(
        resolver: ContentResolver,
        treeUri: Uri,
        parentDocId: String,
        dirName: String,
    ): String {
        val existing = findChildDocumentId(
            resolver,
            treeUri,
            parentDocId,
            dirName,
            requireDirectory = true,
        )
        if (existing != null) return existing
        val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)
        val createdUri = DocumentsContract.createDocument(
            resolver,
            parentUri,
            DocumentsContract.Document.MIME_TYPE_DIR,
            dirName,
        ) ?: throw IllegalStateException("Failed to create SAF directory $dirName")
        return DocumentsContract.getDocumentId(createdUri)
    }

    private fun findChildDocumentId(
        resolver: ContentResolver,
        treeUri: Uri,
        parentDocId: String,
        displayName: String,
        requireDirectory: Boolean = false,
    ): String? {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        resolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getString(0) ?: continue
                val name = cursor.getString(1) ?: continue
                val mime = cursor.getString(2) ?: ""
                if (name == displayName) {
                    if (!requireDirectory || mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                        return id
                    }
                }
            }
        }
        return null
    }

    private fun deleteUri(uriStr: String): Boolean {
        return try {
            val uri = Uri.parse(uriStr)
            DocumentsContract.deleteDocument(activity.contentResolver, uri)
        } catch (_: Exception) {
            false
        }
    }

    private fun existsUri(uriStr: String): Boolean {
        return try {
            val parsed = Uri.parse(uriStr)
            val queryUri = if (isPureTreeUri(parsed)) {
                val docId = DocumentsContract.getTreeDocumentId(parsed)
                DocumentsContract.buildDocumentUriUsingTree(parsed, docId)
            } else {
                parsed
            }
            activity.contentResolver.query(
                queryUri,
                arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID),
                null,
                null,
                null,
            )?.use { cursor -> cursor.moveToFirst() } ?: false
        } catch (_: Exception) {
            false
        }
    }

    private fun isPureTreeUri(uri: Uri): Boolean {
        val segments = uri.pathSegments ?: return false
        return segments.size == 2 && segments[0] == "tree"
    }

    private fun getTreeSize(treeUriStr: String): Long {
        return try {
            val treeUri = Uri.parse(treeUriStr)
            val rootDocId = DocumentsContract.getTreeDocumentId(treeUri)
            sumDocumentTreeBytes(activity.contentResolver, treeUri, rootDocId)
        } catch (_: Exception) {
            0L
        }
    }

    private fun sumDocumentTreeBytes(
        resolver: ContentResolver,
        treeUri: Uri,
        parentDocId: String,
    ): Long {
        var total = 0L
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE,
        )
        resolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val id = cursor.getString(0) ?: continue
                val mime = cursor.getString(1) ?: ""
                val size = if (cursor.isNull(2)) 0L else cursor.getLong(2)
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    total += sumDocumentTreeBytes(resolver, treeUri, id)
                } else if (size > 0L) {
                    total += size
                }
            }
        }
        return total
    }

    private fun clearTree(treeUriStr: String): Boolean {
        return try {
            val resolver = activity.contentResolver
            val treeUri = Uri.parse(treeUriStr)
            val rootDocId = DocumentsContract.getTreeDocumentId(treeUri)
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, rootDocId)
            val childIds = mutableListOf<String>()
            resolver.query(
                childrenUri,
                arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID),
                null,
                null,
                null,
            )?.use { cursor ->
                while (cursor.moveToNext()) {
                    cursor.getString(0)?.let { childIds.add(it) }
                }
            }
            for (childId in childIds) {
                val childUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, childId)
                try {
                    DocumentsContract.deleteDocument(resolver, childUri)
                } catch (_: Exception) {
                    // Best effort deletion.
                }
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun copyUriToTemp(uriStr: String, fileExtension: String?): String? {
        return try {
            val parsed = Uri.parse(uriStr)
            val input = activity.contentResolver.openInputStream(parsed) ?: return null
            val relayDir = File(activity.cacheDir, "cast_saf_relay").apply { mkdirs() }
            val safeExt = (fileExtension ?: "")
                .trim()
                .lowercase()
                .replace(Regex("[^a-z0-9]"), "")
            val suffix = if (safeExt.isNotEmpty()) ".$safeExt" else ".bin"
            val outFile = File.createTempFile("saf_", suffix, relayDir)
            input.use { src ->
                outFile.outputStream().use { dst ->
                    src.copyTo(dst)
                }
            }
            outFile.absolutePath
        } catch (_: Exception) {
            null
        }
    }

    private fun listFilesInTree(treeUriStr: String): List<Map<String, Any?>> {
        val resolver = activity.contentResolver
        val treeUri = Uri.parse(treeUriStr)
        val rootDocId = DocumentsContract.getTreeDocumentId(treeUri) ?: return emptyList()
        val out = mutableListOf<Map<String, Any?>>()
        val visitedDirs = mutableSetOf<String>(rootDocId)
        collectFilesInTree(resolver, treeUri, rootDocId, "", out, visitedDirs)
        return out
    }

    private fun collectFilesInTree(
        resolver: ContentResolver,
        treeUri: Uri,
        parentDocId: String,
        prefix: String,
        out: MutableList<Map<String, Any?>>,
        visitedDirs: MutableSet<String>,
    ) {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE,
            DocumentsContract.Document.COLUMN_LAST_MODIFIED,
        )
        try {
            resolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
                while (cursor.moveToNext()) {
                    val id = cursor.getString(0) ?: continue
                    val name = cursor.getString(1)?.trim() ?: continue
                    if (name.isEmpty()) continue
                    val mime = cursor.getString(2) ?: ""
                    val size = if (cursor.isNull(3)) 0L else cursor.getLong(3)
                    val lastModified = if (cursor.isNull(4)) 0L else cursor.getLong(4)
                    val relativePath = if (prefix.isEmpty()) name else "$prefix/$name"
                    if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                        if (name.startsWith(".")) continue
                        if (visitedDirs.add(id)) {
                            collectFilesInTree(resolver, treeUri, id, relativePath, out, visitedDirs)
                        }
                    } else {
                        val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, id)
                        out.add(
                            mapOf(
                                "uri" to docUri.toString(),
                                "name" to name,
                                "relativePath" to relativePath,
                                "size" to size,
                                "lastModified" to lastModified,
                                "mimeType" to mime,
                            ),
                        )
                    }
                }
            }
        } catch (_: Exception) {
            // Skip unreadable subdirectories without failing the entire tree walk.
        }
    }
}
