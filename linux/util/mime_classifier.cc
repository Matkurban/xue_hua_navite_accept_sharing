#include "util/mime_classifier.h"

#include <cstring>

const gchar* xue_hua_classify_mime_type(const gchar* mime_type) {
  if (mime_type == nullptr) {
    return "file";
  }
  if (g_ascii_strncasecmp(mime_type, "image/", 6) == 0) {
    return "image";
  }
  if (g_ascii_strncasecmp(mime_type, "video/", 6) == 0) {
    return "video";
  }
  if (g_ascii_strncasecmp(mime_type, "audio/", 6) == 0) {
    return "audio";
  }
  return "file";
}

gboolean xue_hua_is_strict_url(const gchar* text) {
  if (text == nullptr) {
    return FALSE;
  }

  g_autofree gchar* trimmed = g_strdup(text);
  g_strstrip(trimmed);
  if (trimmed[0] == '\0') {
    return FALSE;
  }

  for (const gchar* p = trimmed; *p != '\0'; ++p) {
    if (*p == ' ' || *p == '\t' || *p == '\r' || *p == '\n') {
      return FALSE;
    }
  }

  return g_ascii_strncasecmp(trimmed, "http://", 7) == 0 ||
         g_ascii_strncasecmp(trimmed, "https://", 8) == 0;
}
