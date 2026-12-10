package com.kurban.xue_hua_navite_accept_sharing.storage

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import com.kurban.xue_hua_navite_accept_sharing.constants.SharingConstants
import com.kurban.xue_hua_navite_accept_sharing.util.MimeClassifier
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
import java.util.concurrent.atomic.AtomicLong

internal class SharedFileResolver {
    private val copySequence = AtomicLong(0)

    fun resolveUriItem(
        context: Context,
        uri: Uri,
        intentMimeType: String?,
        subject: String?
    ): Map<String, Any?>? {
        val scheme = uri.scheme?.lowercase(Locale.ROOT)

        if (scheme == "file") {
            val path = uri.path ?: return null
            val file = File(path)
            val fileName = file.name.ifEmpty { "shared_file" }
            val mimeType = MimeClassifier.resolveMimeType(context, uri, fileName, intentMimeType)
            val itemType = MimeClassifier.classifyMimeType(mimeType)
            return mapOf(
                "type" to itemType,
                "content" to file.absolutePath,
                "fileName" to fileName,
                "mimeType" to mimeType,
                "fileSize" to if (file.exists()) file.length() else null,
                "extra" to if (subject != null) mapOf("subject" to subject) else null
            )
        }

        val resolver = context.contentResolver
        var displayName: String? = null
        var fileSize: Long? = null

        try {
            resolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIdx >= 0 && !cursor.isNull(nameIdx)) {
                        displayName = cursor.getString(nameIdx)
                    }
                    val sizeIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (sizeIdx >= 0 && !cursor.isNull(sizeIdx)) {
                        fileSize = cursor.getLong(sizeIdx)
                    }
                }
            }
        } catch (_: Exception) {
            // Ignore metadata query failures and fallback to URI segment.
        }

        val mimeType = MimeClassifier.resolveMimeType(context, uri, displayName, intentMimeType)
        val safeFileName =
            MimeClassifier.sanitizeFileName(displayName ?: uri.lastPathSegment, mimeType)
        val copiedFile = copyUriToCache(context, uri, safeFileName) ?: return null
        val resolvedSize = fileSize ?: copiedFile.length()
        val itemType = MimeClassifier.classifyMimeType(mimeType)

        return mapOf(
            "type" to itemType,
            "content" to copiedFile.absolutePath,
            "fileName" to safeFileName,
            "mimeType" to mimeType,
            "fileSize" to resolvedSize,
            "extra" to if (subject != null) mapOf("subject" to subject) else null
        )
    }

    fun cleanupSharedCacheDirectory(context: Context?): Boolean {
        return context == null || try {
            val dir = File(context.cacheDir, SharingConstants.SHARED_CACHE_DIR)
            !dir.exists() || dir.deleteRecursively()
        } catch (_: Exception) {
            false
        }
    }

    private fun copyUriToCache(context: Context, uri: Uri, fileName: String): File? {
        return try {
            val dir = File(context.cacheDir, SharingConstants.SHARED_CACHE_DIR)
            if (!dir.exists()) {
                dir.mkdirs()
            }
            val uniquePrefix = "${System.currentTimeMillis()}_${copySequence.incrementAndGet()}"
            val destFile = File(dir, "${uniquePrefix}_$fileName")
            context.contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(destFile).use { output ->
                    input.copyTo(output, bufferSize = 64 * 1024)
                }
            } ?: return null
            destFile
        } catch (_: Exception) {
            null
        }
    }
}
