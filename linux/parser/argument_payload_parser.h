#ifndef FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_ARGUMENT_PAYLOAD_PARSER_H_
#define FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_ARGUMENT_PAYLOAD_PARSER_H_

#include <flutter_linux/flutter_linux.h>

FlValue* parse_shared_arguments(const gchar* const* args, gint argc);
FlValue* parse_proc_cmdline(void);

#endif  // FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_ARGUMENT_PAYLOAD_PARSER_H_
