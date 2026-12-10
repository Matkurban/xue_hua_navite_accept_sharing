#ifndef FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_MIME_CLASSIFIER_H_
#define FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_MIME_CLASSIFIER_H_

#include <string>

namespace xue_hua_navite_accept_sharing {

class MimeClassifier {
 public:
  static std::string ToLower(std::string value);
  static bool StartsWithIgnoreCase(const std::string &str,
                                   const std::string &prefix);
  static bool IsStrictUrl(const std::string &text);
  static std::string DetectMimeTypeFromExtension(
      const std::string &ext_with_dot);
  static std::string ClassifyMimeType(const std::string &mime);
};

}  // namespace xue_hua_navite_accept_sharing

#endif  // FLUTTER_PLUGIN_XUE_HUA_NAVITE_ACCEPT_SHARING_MIME_CLASSIFIER_H_
