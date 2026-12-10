package com.kurban.xue_hua_navite_accept_sharing.parser

import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import com.kurban.xue_hua_navite_accept_sharing.storage.SharedFileResolver
import com.kurban.xue_hua_navite_accept_sharing.util.MimeClassifier
import java.util.Locale

internal class IntentPayloadExtractor(
    private val fileResolver: SharedFileResolver
) {
    fun extract(intent: Intent, context: Context?): Map<String, Any?>? {
        val action = intent.action ?: return null
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)
            ?: intent.getStringExtra(Intent.EXTRA_TITLE)
        val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)
        val items = mutableListOf<Map<String, Any?>>()

        when (action) {
            Intent.ACTION_SEND -> {
                val streamUri = getParcelableUriExtra(intent, Intent.EXTRA_STREAM)
                    ?: extractFirstClipDataUri(intent.clipData)
                if (streamUri != null && context != null) {
                    fileResolver.resolveUriItem(context, streamUri, intent.type, subject)
                        ?.let { items.add(it) }
                }
                if (!sharedText.isNullOrBlank() && items.isEmpty()) {
                    items.add(MimeClassifier.buildTextItem(sharedText, subject))
                }
            }

            Intent.ACTION_SEND_MULTIPLE -> {
                val uris = getParcelableUriArrayListExtra(intent, Intent.EXTRA_STREAM)
                    ?: extractAllClipDataUris(intent.clipData)
                if (context != null) {
                    for (uri in uris) {
                        fileResolver.resolveUriItem(context, uri, intent.type, subject)
                            ?.let { items.add(it) }
                    }
                }
                if (items.isEmpty() && !sharedText.isNullOrBlank()) {
                    items.add(MimeClassifier.buildTextItem(sharedText, subject))
                }
            }

            Intent.ACTION_VIEW -> {
                val dataUri = intent.data ?: extractFirstClipDataUri(intent.clipData)
                if (dataUri != null) {
                    val scheme = dataUri.scheme?.lowercase(Locale.ROOT)
                    if (scheme == "http" || scheme == "https") {
                        items.add(
                            mapOf(
                                "type" to "url",
                                "content" to dataUri.toString(),
                                "mimeType" to "text/uri-list",
                                "extra" to if (subject != null) mapOf("subject" to subject) else null
                            )
                        )
                    } else if (context != null) {
                        fileResolver.resolveUriItem(context, dataUri, intent.type, subject)
                            ?.let { items.add(it) }
                    }
                }
            }
        }

        if (items.isEmpty() && sharedText.isNullOrBlank()) {
            return null
        }

        return mapOf(
            "items" to items,
            "text" to sharedText,
            "subject" to subject
        )
    }

    private fun getParcelableUriExtra(intent: Intent, name: String): Uri? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(name, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(name)
        }
    }

    private fun getParcelableUriArrayListExtra(intent: Intent, name: String): List<Uri>? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableArrayListExtra(name, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableArrayListExtra(name)
        }
    }

    private fun extractFirstClipDataUri(clipData: ClipData?): Uri? {
        if (clipData == null || clipData.itemCount == 0) return null
        return clipData.getItemAt(0)?.uri
    }

    private fun extractAllClipDataUris(clipData: ClipData?): List<Uri> {
        if (clipData == null) return emptyList()
        val list = mutableListOf<Uri>()
        for (i in 0 until clipData.itemCount) {
            clipData.getItemAt(i)?.uri?.let { list.add(it) }
        }
        return list
    }
}
