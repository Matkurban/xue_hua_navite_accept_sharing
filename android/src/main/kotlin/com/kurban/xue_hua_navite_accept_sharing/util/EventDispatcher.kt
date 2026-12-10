package com.kurban.xue_hua_navite_accept_sharing.util

import io.flutter.plugin.common.EventChannel
import java.util.ArrayDeque

internal class EventDispatcher {
    private var eventSink: EventChannel.EventSink? = null
    private val pendingEvents = ArrayDeque<Map<String, Any?>>()

    fun attach(events: EventChannel.EventSink?) {
        eventSink = events
        while (pendingEvents.isNotEmpty()) {
            val payload = pendingEvents.removeFirst()
            events?.success(payload)
        }
    }

    fun detach() {
        eventSink = null
    }

    fun dispatch(payload: Map<String, Any?>) {
        val sink = eventSink
        if (sink != null) {
            sink.success(payload)
        } else {
            pendingEvents.addLast(payload)
        }
    }

    fun clear() {
        eventSink = null
        pendingEvents.clear()
    }
}
