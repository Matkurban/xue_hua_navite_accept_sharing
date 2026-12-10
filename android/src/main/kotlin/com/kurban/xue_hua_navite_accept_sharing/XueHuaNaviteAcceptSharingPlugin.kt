package com.kurban.xue_hua_navite_accept_sharing

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import com.kurban.xue_hua_navite_accept_sharing.constants.SharingConstants
import com.kurban.xue_hua_navite_accept_sharing.parser.IntentPayloadExtractor
import com.kurban.xue_hua_navite_accept_sharing.storage.SharedFileResolver
import com.kurban.xue_hua_navite_accept_sharing.util.EventDispatcher
import com.kurban.xue_hua_navite_accept_sharing.util.MimeClassifier
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/** XueHuaNaviteAcceptSharingPlugin */
class XueHuaNaviteAcceptSharingPlugin :
    FlutterPlugin,
    MethodCallHandler,
    EventChannel.StreamHandler,
    ActivityAware,
    PluginRegistry.NewIntentListener {

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var applicationContext: Context? = null
    private var activityBinding: ActivityPluginBinding? = null

    private val fileResolver = SharedFileResolver()
    private val payloadExtractor = IntentPayloadExtractor(fileResolver)
    private val eventDispatcher = EventDispatcher()

    private val mainHandler: Handler? by lazy {
        Looper.getMainLooper()?.let { Handler(it) }
    }

    @Volatile
    private var ioExecutor: ExecutorService? = null

    @Volatile
    internal var initialPayload: Map<String, Any?>? = null

    override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = flutterPluginBinding.applicationContext
        ensureIoExecutor()

        methodChannel = MethodChannel(
            flutterPluginBinding.binaryMessenger,
            SharingConstants.METHOD_CHANNEL_NAME
        ).also { it.setMethodCallHandler(this) }

        eventChannel = EventChannel(
            flutterPluginBinding.binaryMessenger,
            SharingConstants.EVENT_CHANNEL_NAME
        ).also { it.setStreamHandler(this) }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        eventDispatcher.clear()
        ioExecutor?.shutdownNow()
        ioExecutor = null
        applicationContext = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "getInitialSharing" -> {
                val executor = ioExecutor
                if (executor != null && !executor.isShutdown) {
                    executor.execute {
                        val payload = initialPayload
                        postToMain { result.success(payload) }
                    }
                } else {
                    result.success(initialPayload)
                }
            }

            "clearInitialSharing" -> {
                initialPayload = null
                val executor = ioExecutor
                if (executor != null && !executor.isShutdown) {
                    executor.execute {
                        initialPayload = null
                        postToMain { result.success(null) }
                    }
                } else {
                    result.success(null)
                }
            }

            "cleanupTempFiles" -> {
                val context = resolveContext()
                val executor = ensureIoExecutor()
                executor.execute {
                    val cleaned = fileResolver.cleanupSharedCacheDirectory(context)
                    postToMain {
                        if (cleaned) {
                            result.success(null)
                        } else {
                            result.error(
                                "CLEANUP_ERROR",
                                "Failed to clean up temporary files.",
                                null
                            )
                        }
                    }
                }
            }

            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventDispatcher.attach(events)
    }

    override fun onCancel(arguments: Any?) {
        eventDispatcher.detach()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addOnNewIntentListener(this)
        binding.activity.intent?.let { intent ->
            processIntent(intent, isInitial = true)
        }
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding?.removeOnNewIntentListener(this)
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addOnNewIntentListener(this)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeOnNewIntentListener(this)
        activityBinding = null
    }

    override fun onNewIntent(intent: Intent): Boolean {
        activityBinding?.activity?.intent = intent
        return processIntent(intent, isInitial = false)
    }

    internal fun processIntent(intent: Intent, isInitial: Boolean): Boolean {
        val action = intent.action
        if (action == null ||
            (action != Intent.ACTION_SEND &&
                    action != Intent.ACTION_SEND_MULTIPLE &&
                    action != Intent.ACTION_VIEW)
        ) {
            return false
        }

        if (isInitial && intent.getBooleanExtra(SharingConstants.INTENT_CONSUMED_KEY, false)) {
            return false
        }
        intent.putExtra(SharingConstants.INTENT_CONSUMED_KEY, true)

        val context = resolveContext()
        val executor = ensureIoExecutor()
        executor.execute {
            val payload = payloadExtractor.extract(intent, context)
            if (payload != null) {
                if (isInitial) {
                    initialPayload = payload
                } else {
                    postToMain {
                        eventDispatcher.dispatch(payload)
                    }
                }
            }
        }
        return true
    }

    internal fun buildTextItem(text: String, subject: String?): Map<String, Any?> {
        return MimeClassifier.buildTextItem(text, subject)
    }

    private fun resolveContext(): Context? {
        return applicationContext ?: activityBinding?.activity?.applicationContext
    }

    @Synchronized
    private fun ensureIoExecutor(): ExecutorService {
        val current = ioExecutor
        if (current != null && !current.isShutdown) {
            return current
        }
        val created = Executors.newSingleThreadExecutor()
        ioExecutor = created
        return created
    }

    private fun postToMain(action: () -> Unit) {
        val handler = mainHandler
        if (handler != null) {
            handler.post(action)
        } else {
            action()
        }
    }
}
