package com.kurban.xue_hua_navite_accept_sharing.util

import android.content.Context
import android.net.Uri
import android.webkit.MimeTypeMap
import java.util.Locale

internal object MimeClassifier {
    fun resolveMimeType(
        context: Context,
        uri: Uri,
        fileName: String?,
        fallbackMime: String?
    ): String {
        val resolverType = try {
            context.contentResolver.getType(uri)
        } catch (_: Exception) {
            null
        }
        if (!resolverType.isNullOrBlank() && resolverType != "*/*") {
            return resolverType
        }
        if (!fileName.isNullOrBlank()) {
            val ext = fileName.substringAfterLast('.', "").lowercase(Locale.ROOT)
            if (ext.isNotEmpty()) {
                val mapped = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext)
                if (!mapped.isNullOrBlank()) {
                    return mapped
                }
            }
        }
        if (!fallbackMime.isNullOrBlank() && fallbackMime != "*/*") {
            return fallbackMime
        }
        return "application/octet-stream"
    }

    fun classifyMimeType(mimeType: String): String {
        val lower = mimeType.lowercase(Locale.ROOT)
        return when {
            lower.startsWith("image/") -> "image"
            lower.startsWith("video/") -> "video"
            lower.startsWith("audio/") -> "audio"
            else -> "file"
        }
    }

    fun sanitizeFileName(rawName: String?, mimeType: String): String {
        val cleaned = (rawName ?: "shared_file")
            .substringAfterLast('/')
            .replace(Regex("[^a-zA-Z0-9._\\-\\u4e00-\\u9fa5 ()]"), "_")
            .ifBlank { "shared_file" }
        if (cleaned.contains('.')) {
            return cleaned
        }
        val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(mimeType)
        return if (!ext.isNullOrBlank()) "$cleaned.$ext" else cleaned
    }

    fun buildTextItem(text: String, subject: String?): Map<String, Any?> {
        val trimmed = text.trim()
        val isUrl = !trimmed.contains(" ") &&
                !trimmed.contains("\t") &&
                !trimmed.contains("\r") &&
                !trimmed.contains("\n") &&
                (trimmed.startsWith("http://", ignoreCase = true) ||
                        trimmed.startsWith("https://", ignoreCase = true))
        return mapOf(
            "type" to if (isUrl) "url" else "text",
            "content" to text,
            "mimeType" to if (isUrl) "text/uri-list" else "text/plain",
            "extra" to if (subject != null) mapOf("subject" to subject) else null
        )
    }
}
