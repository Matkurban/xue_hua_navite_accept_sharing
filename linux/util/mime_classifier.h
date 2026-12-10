#ifndef FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_MIME_CLASSIFIER_H_
#define FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_MIME_CLASSIFIER_H_

#include <glib.h>

const gchar* xue_hua_classify_mime_type(const gchar* mime_type);
gboolean xue_hua_is_strict_url(const gchar* text);

#endif  // FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_MIME_CLASSIFIER_H_
