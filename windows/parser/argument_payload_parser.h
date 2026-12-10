#ifndef FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_ARGUMENT_PAYLOAD_PARSER_H_
#define FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_ARGUMENT_PAYLOAD_PARSER_H_

#include <flutter/encodable_value.h>

#include <optional>
#include <string>
#include <vector>

namespace xue_hua_navite_accept_sharing {

class ArgumentPayloadParser {
 public:
  static std::string WideToUtf8(const std::wstring &wstr);
  static std::wstring Utf8ToWide(const std::string &str);
  static std::vector<std::string> ReadProcessCommandLineArgs();
  static std::vector<std::string> SplitCopyDataArgs(const char *data,
                                                    size_t length);
  static std::optional<flutter::EncodableMap> BuildPayload(
      const std::vector<std::string> &args);
};

}  // namespace xue_hua_navite_accept_sharing

#endif  // FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_ARGUMENT_PAYLOAD_PARSER_H_
