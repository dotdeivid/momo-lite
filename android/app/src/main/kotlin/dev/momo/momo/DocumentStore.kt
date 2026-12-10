package dev.momo.momo

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import java.io.ByteArrayOutputStream
import java.io.InputStream

/**
 * Single documents through the Storage Access Framework, read only: text, names,
 * images and shared text. Blocking calls: run them off the main thread.
 */
class DocumentStore(private val context: Context) {
    private val contentResolver get() = context.contentResolver

    /** Keeps read access to [uri] across restarts (Momo Lite never writes). */
    fun persist(uri: Uri) {
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: SecurityException) {
            // Not persistable (e.g. a one-off "Open with" grant); the session grant still works.
        }
        pruneGrants(keep = uri)
    }

    /**
     * The OS keeps at most 128 persisted grants (512 from Android 11) and refuses new ones
     * beyond that. Past [GRANT_PRUNE_PERCENT] of the cap, releases the oldest single-document
     * grants; folder (tree) grants hold images and are never released here.
     */
    private fun pruneGrants(keep: Uri) {
        try {
            val cap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) 512 else 128
            val limit = cap * GRANT_PRUNE_PERCENT / 100
            val all = contentResolver.persistedUriPermissions
            if (all.size <= limit) return
            val oldest = all
                .filter { it.uri != keep && !DocumentsContract.isTreeUri(it.uri) }
                .sortedBy { it.persistedTime }
            for (grant in oldest.take(all.size - limit)) {
                var flags = 0
                if (grant.isReadPermission) flags = flags or Intent.FLAG_GRANT_READ_URI_PERMISSION
                if (grant.isWritePermission) flags = flags or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                try {
                    contentResolver.releasePersistableUriPermission(grant.uri, flags)
                } catch (_: Exception) {
                }
            }
        } catch (_: Exception) {
            // Pruning is best effort: a failure must not break opening the document.
        }
    }

    /**
     * Another app can send a `file://` URI that points into this app's private data (the
     * activity is exported). Refuses those; `content://` and files elsewhere stay allowed.
     */
    private fun requireNotPrivate(uri: Uri) {
        if (uri.scheme != "file") return
        val path = uri.path ?: error("Invalid file URI")
        val file = try {
            java.io.File(path).canonicalFile
        } catch (_: java.io.IOException) {
            error("Invalid file URI")
        }
        val info = context.applicationInfo
        for (dir in listOfNotNull(info.dataDir, info.deviceProtectedDataDir)) {
            val root = try {
                java.io.File(dir).canonicalFile
            } catch (_: java.io.IOException) {
                continue
            }
            if (file == root || file.path.startsWith(root.path + java.io.File.separator)) {
                error("This file cannot be opened")
            }
        }
    }

    fun readDocument(uri: Uri): Map<String, String> {
        requireNotPrivate(uri)
        val stream = contentResolver.openInputStream(uri) ?: error("Cannot open $uri")
        val bytes = stream.use { input ->
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                out.write(buffer, 0, n)
                if (out.size() > MAX_DOCUMENT_BYTES) error("The file is too large to open")
            }
            out.toByteArray()
        }
        return mapOf(
            "uri" to uri.toString(),
            "name" to displayName(uri),
            "text" to String(bytes, Charsets.UTF_8),
        )
    }

    fun displayName(uri: Uri): String {
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val name = c.getString(0)
                    if (!name.isNullOrBlank()) return name
                }
            }
        } catch (_: Exception) {
        }
        return uri.lastPathSegment?.substringAfterLast('/') ?: "Untitled.md"
    }

    /** UTF-8 text of [uri], or `null` when it is larger than [limit] bytes. */
    fun readLimited(uri: Uri, limit: Int): String? {
        requireNotPrivate(uri)
        val stream = contentResolver.openInputStream(uri) ?: return null
        return stream.use { readTextLimited(it, limit) }
    }

    private fun readTextLimited(input: InputStream, limit: Int): String? {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(64 * 1024)
        while (true) {
            val n = input.read(buffer)
            if (n < 0) break
            out.write(buffer, 0, n)
            if (out.size() > limit) return null
        }
        return out.toString("UTF-8")
    }

    /** Text of an ACTION_SEND intent as `{text, name}`; falls back to a shared text file. Blocking IO. */
    fun readShared(intent: Intent): Map<String, String?>? {
        var name = intent.getStringExtra(Intent.EXTRA_SUBJECT) ?: intent.getStringExtra(Intent.EXTRA_TITLE)
        var text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
        if (text.isNullOrEmpty()) {
            @Suppress("DEPRECATION")
            val stream = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            } ?: return null
            text = readLimited(stream, MAX_SEARCH_BYTES * 4) ?: return null
            name = displayName(stream)
        }
        return mapOf("text" to text, "name" to name?.takeIf { it.isNotBlank() })
    }

    fun mimeFromName(name: String): String? {
        val ext = name.substringAfterLast('.', "").lowercase()
        return if (ext.isEmpty()) null else MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext)
    }

    /** Image bytes plus mime type, for the platform channel (no base64 detour). */
    fun readImage(uri: Uri): Map<String, Any> {
        requireNotPrivate(uri)
        val declared = contentResolver.openAssetFileDescriptor(uri, "r")?.use { it.length } ?: -1L
        if (declared > MAX_IMAGE_BYTES) error("Image is larger than 15 MB")
        val stream = contentResolver.openInputStream(uri) ?: error("Cannot open $uri")
        val out = ByteArrayOutputStream(if (declared > 0) declared.toInt() else 64 * 1024)
        stream.use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                out.write(buffer, 0, n)
                if (out.size() > MAX_IMAGE_BYTES) error("Image is larger than 15 MB")
            }
        }
        val mime = contentResolver.getType(uri)?.takeIf { it.startsWith("image/") }
            ?: mimeFromName(displayName(uri))
            ?: "image/png"
        return mapOf("bytes" to out.toByteArray(), "mime" to mime)
    }

    companion object {
        /** Documents above this size are not opened (they would be too slow to render). */
        private const val MAX_DOCUMENT_BYTES = 10 * 1024 * 1024
        /** Persisted grants are pruned above this share (percent) of the OS cap. */
        private const val GRANT_PRUNE_PERCENT = 80
        private const val MAX_IMAGE_BYTES = 15 * 1024 * 1024
        const val MAX_SEARCH_BYTES = 2 * 1024 * 1024
    }
}
