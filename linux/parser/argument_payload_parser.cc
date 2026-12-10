#include "parser/argument_payload_parser.h"

#include <gio/gio.h>

#include <cstring>

#include "util/mime_classifier.h"

static FlValue* build_file_item(const gchar* file_path) {
  g_autoptr(GFile) gfile = g_file_new_for_path(file_path);
  g_autoptr(GError) error = nullptr;
  g_autoptr(GFileInfo) info = g_file_query_info(
      gfile,
      G_FILE_ATTRIBUTE_STANDARD_TYPE ","
      G_FILE_ATTRIBUTE_STANDARD_DISPLAY_NAME ","
      G_FILE_ATTRIBUTE_STANDARD_CONTENT_TYPE ","
      G_FILE_ATTRIBUTE_STANDARD_SIZE,
      G_FILE_QUERY_INFO_NONE, nullptr, &error);

  if (info == nullptr ||
      g_file_info_get_file_type(info) == G_FILE_TYPE_DIRECTORY) {
    return nullptr;
  }

  const gchar* display_name = g_file_info_get_display_name(info);
  const gchar* content_type = g_file_info_get_content_type(info);
  g_autofree gchar* mime_type =
      content_type != nullptr ? g_content_type_get_mime_type(content_type)
                              : g_strdup("application/octet-stream");
  goffset file_size = g_file_info_get_size(info);
  const gchar* item_type = xue_hua_classify_mime_type(mime_type);

  FlValue* item = fl_value_new_map();
  fl_value_set_string_take(item, "type", fl_value_new_string(item_type));
  fl_value_set_string_take(item, "content", fl_value_new_string(file_path));
  if (display_name != nullptr) {
    fl_value_set_string_take(item, "fileName",
                             fl_value_new_string(display_name));
  }
  if (mime_type != nullptr) {
    fl_value_set_string_take(item, "mimeType", fl_value_new_string(mime_type));
  }
  fl_value_set_string_take(item, "fileSize", fl_value_new_int(file_size));
  return item;
}

static FlValue* build_text_item(const gchar* text) {
  gboolean is_url = xue_hua_is_strict_url(text);
  FlValue* item = fl_value_new_map();
  fl_value_set_string_take(item, "type",
                           fl_value_new_string(is_url ? "url" : "text"));
  fl_value_set_string_take(item, "content", fl_value_new_string(text));
  fl_value_set_string_take(
      item, "mimeType",
      fl_value_new_string(is_url ? "text/uri-list" : "text/plain"));
  return item;
}

FlValue* parse_shared_arguments(const gchar* const* args, gint argc) {
  if (args == nullptr || argc <= 0) {
    return nullptr;
  }

  g_autoptr(FlValue) items = fl_value_new_list();
  g_autofree gchar* shared_text = nullptr;

  for (gint i = 0; i < argc; ++i) {
    const gchar* arg = args[i];
    if (arg == nullptr || arg[0] == '\0') {
      continue;
    }

    if (g_strcmp0(arg, "--text") == 0 && i + 1 < argc) {
      const gchar* next_arg = args[++i];
      if (shared_text == nullptr) {
        shared_text = g_strdup(next_arg);
      }
      fl_value_append_take(items, build_text_item(next_arg));
      continue;
    }

    if (g_str_has_prefix(arg, "--")) {
      continue;
    }

    if (g_ascii_strncasecmp(arg, "file://", 7) == 0) {
      g_autofree gchar* local_path = g_filename_from_uri(arg, nullptr, nullptr);
      if (local_path != nullptr &&
          g_file_test(local_path, G_FILE_TEST_IS_REGULAR)) {
        FlValue* file_item = build_file_item(local_path);
        if (file_item != nullptr) {
          fl_value_append_take(items, file_item);
          continue;
        }
      }
    }

    if (xue_hua_is_strict_url(arg)) {
      fl_value_append_take(items, build_text_item(arg));
      continue;
    }

    if (g_file_test(arg, G_FILE_TEST_IS_REGULAR)) {
      FlValue* file_item = build_file_item(arg);
      if (file_item != nullptr) {
        fl_value_append_take(items, file_item);
        continue;
      }
    }

    if (shared_text == nullptr) {
      shared_text = g_strdup(arg);
    }
    fl_value_append_take(items, build_text_item(arg));
  }

  if (fl_value_get_length(items) == 0 && shared_text == nullptr) {
    return nullptr;
  }

  FlValue* payload = fl_value_new_map();
  fl_value_set_string_take(payload, "items", fl_value_ref(items));
  if (shared_text != nullptr) {
    fl_value_set_string_take(payload, "text", fl_value_new_string(shared_text));
  }
  return payload;
}

FlValue* parse_proc_cmdline(void) {
  g_autofree gchar* cmdline = nullptr;
  gsize length = 0;
  if (!g_file_get_contents("/proc/self/cmdline", &cmdline, &length, nullptr) ||
      length == 0) {
    return nullptr;
  }

  GPtrArray* ptr_array = g_ptr_array_new();
  gsize offset = 0;
  gboolean first = TRUE;
  while (offset < length) {
    const gchar* token = cmdline + offset;
    gsize token_len = strlen(token);
    if (!first && token_len > 0) {
      g_ptr_array_add(ptr_array, const_cast<gchar*>(token));
    }
    first = FALSE;
    offset += token_len + 1;
  }

  FlValue* payload = parse_shared_arguments(
      reinterpret_cast<const gchar* const*>(ptr_array->pdata),
      static_cast<gint>(ptr_array->len));
  g_ptr_array_free(ptr_array, TRUE);
  return payload;
}
