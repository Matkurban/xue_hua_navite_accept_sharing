#include "include/xue_hua_navite_accept_sharing/xue_hua_navite_accept_sharing_plugin.h"

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

#include <cstring>

#include "parser/argument_payload_parser.h"
#include "xue_hua_navite_accept_sharing_plugin_private.h"

#define XUE_HUA_NAVITE_ACCEPT_SHARING_PLUGIN(obj) \
  (G_TYPE_CHECK_INSTANCE_CAST((obj), xue_hua_navite_accept_sharing_plugin_get_type(), \
                              XueHuaNaviteAcceptSharingPlugin))

struct _XueHuaNaviteAcceptSharingPlugin {
  GObject parent_instance;
  FlValue* initial_payload;
  FlEventChannel* event_channel;
  gboolean events_listening;
  gboolean has_launched;
  GPtrArray* pending_events;
};

G_DEFINE_TYPE(XueHuaNaviteAcceptSharingPlugin,
              xue_hua_navite_accept_sharing_plugin,
              g_object_get_type())

// Weak pointer to the registered plugin instance for runner warm-start dispatch.
static XueHuaNaviteAcceptSharingPlugin* g_plugin_instance = nullptr;

static void flush_pending_events(XueHuaNaviteAcceptSharingPlugin* self) {
  if (self == nullptr || !self->events_listening ||
      self->event_channel == nullptr || self->pending_events == nullptr ||
      self->pending_events->len == 0) {
    return;
  }

  for (guint i = 0; i < self->pending_events->len; ++i) {
    FlValue* payload =
        static_cast<FlValue*>(g_ptr_array_index(self->pending_events, i));
    if (payload == nullptr) {
      continue;
    }
    g_autoptr(GError) error = nullptr;
    if (!fl_event_channel_send(self->event_channel, payload, nullptr, &error)) {
      g_warning("xue_hua_navite_accept_sharing: failed to flush share event: %s",
                error != nullptr ? error->message : "unknown");
    }
  }
  g_ptr_array_set_size(self->pending_events, 0);
}

static void emit_or_store_payload(XueHuaNaviteAcceptSharingPlugin* self,
                                  FlValue* payload) {
  if (payload == nullptr || self == nullptr) {
    return;
  }

  if (self->events_listening && self->event_channel != nullptr) {
    g_autoptr(GError) error = nullptr;
    if (!fl_event_channel_send(self->event_channel, payload, nullptr, &error)) {
      g_warning("xue_hua_navite_accept_sharing: failed to emit share event: %s",
                error != nullptr ? error->message : "unknown");
    }
    fl_value_unref(payload);
    return;
  }

  if (!self->has_launched) {
    if (self->initial_payload == nullptr) {
      self->initial_payload = payload;
      return;
    }
    if (fl_value_equal(self->initial_payload, payload)) {
      // Ignore duplicate cold-start dispatch matching /proc/self/cmdline.
      fl_value_unref(payload);
      return;
    }
  }

  if (self->pending_events != nullptr) {
    g_ptr_array_add(self->pending_events, payload);
  } else {
    fl_value_unref(payload);
  }
}

void xue_hua_navite_accept_sharing_plugin_dispatch_arguments(
    const gchar* const* args,
    gint argc) {
  if (g_plugin_instance == nullptr) {
    return;
  }
  FlValue* payload = parse_shared_arguments(args, argc);
  if (payload == nullptr) {
    return;
  }
  emit_or_store_payload(g_plugin_instance, payload);
}

static void xue_hua_navite_accept_sharing_plugin_handle_method_call(
    XueHuaNaviteAcceptSharingPlugin* self,
    FlMethodCall* method_call) {
  g_autoptr(FlMethodResponse) response = nullptr;
  const gchar* method = fl_method_call_get_name(method_call);

  if (strcmp(method, "getInitialSharing") == 0) {
    self->has_launched = TRUE;
    if (self->initial_payload != nullptr) {
      response = FL_METHOD_RESPONSE(
          fl_method_success_response_new(self->initial_payload));
    } else {
      g_autoptr(FlValue) null_val = fl_value_new_null();
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(null_val));
    }
  } else if (strcmp(method, "clearInitialSharing") == 0) {
    self->has_launched = TRUE;
    g_clear_pointer(&self->initial_payload, fl_value_unref);
    g_autoptr(FlValue) null_val = fl_value_new_null();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(null_val));
  } else if (strcmp(method, "cleanupTempFiles") == 0) {
    // Linux uses original file paths from argv / Open with; no staged copies.
    g_autoptr(FlValue) null_val = fl_value_new_null();
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(null_val));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }

  fl_method_call_respond(method_call, response, nullptr);
}

static void xue_hua_navite_accept_sharing_plugin_dispose(GObject* object) {
  XueHuaNaviteAcceptSharingPlugin* self =
      XUE_HUA_NAVITE_ACCEPT_SHARING_PLUGIN(object);
  if (g_plugin_instance == self) {
    g_plugin_instance = nullptr;
  }
  g_clear_pointer(&self->initial_payload, fl_value_unref);
  g_clear_pointer(&self->pending_events, g_ptr_array_unref);
  g_clear_object(&self->event_channel);
  G_OBJECT_CLASS(xue_hua_navite_accept_sharing_plugin_parent_class)
      ->dispose(object);
}

static void xue_hua_navite_accept_sharing_plugin_class_init(
    XueHuaNaviteAcceptSharingPluginClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = xue_hua_navite_accept_sharing_plugin_dispose;
}

static void xue_hua_navite_accept_sharing_plugin_init(
    XueHuaNaviteAcceptSharingPlugin* self) {
  // Cold-start fallback when the host does not call dispatch_arguments.
  self->initial_payload = parse_proc_cmdline();
  self->event_channel = nullptr;
  self->events_listening = FALSE;
  self->has_launched = FALSE;
  self->pending_events = g_ptr_array_new_with_free_func(
      reinterpret_cast<GDestroyNotify>(fl_value_unref));
}

static void method_call_cb(FlMethodChannel* /*channel*/,
                           FlMethodCall* method_call,
                           gpointer user_data) {
  XueHuaNaviteAcceptSharingPlugin* plugin =
      XUE_HUA_NAVITE_ACCEPT_SHARING_PLUGIN(user_data);
  xue_hua_navite_accept_sharing_plugin_handle_method_call(plugin, method_call);
}

static FlMethodErrorResponse* event_listen_cb(FlEventChannel* /*channel*/,
                                              FlValue* /*args*/,
                                              gpointer user_data) {
  XueHuaNaviteAcceptSharingPlugin* plugin =
      XUE_HUA_NAVITE_ACCEPT_SHARING_PLUGIN(user_data);
  plugin->events_listening = TRUE;
  flush_pending_events(plugin);
  return nullptr;
}

static FlMethodErrorResponse* event_cancel_cb(FlEventChannel* /*channel*/,
                                              FlValue* /*args*/,
                                              gpointer user_data) {
  XueHuaNaviteAcceptSharingPlugin* plugin =
      XUE_HUA_NAVITE_ACCEPT_SHARING_PLUGIN(user_data);
  plugin->events_listening = FALSE;
  return nullptr;
}

void xue_hua_navite_accept_sharing_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  XueHuaNaviteAcceptSharingPlugin* plugin = XUE_HUA_NAVITE_ACCEPT_SHARING_PLUGIN(
      g_object_new(xue_hua_navite_accept_sharing_plugin_get_type(), nullptr));
  g_plugin_instance = plugin;

  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) channel =
      fl_method_channel_new(fl_plugin_registrar_get_messenger(registrar),
                            "xue_hua_navite_accept_sharing",
                            FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, method_call_cb,
                                            g_object_ref(plugin),
                                            g_object_unref);

  plugin->event_channel =
      fl_event_channel_new(fl_plugin_registrar_get_messenger(registrar),
                           "xue_hua_navite_accept_sharing/events",
                           FL_METHOD_CODEC(codec));
  fl_event_channel_set_stream_handlers(plugin->event_channel, event_listen_cb,
                                       event_cancel_cb, g_object_ref(plugin),
                                       g_object_unref);

  g_object_unref(plugin);
}
