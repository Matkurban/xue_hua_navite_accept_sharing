#include "parser/argument_payload_parser.h"

#include <windows.h>
#include <shellapi.h>

#include <filesystem>

#include "util/mime_classifier.h"

namespace xue_hua_navite_accept_sharing {

std::string ArgumentPayloadParser::WideToUtf8(const std::wstring &wstr) {
  if (wstr.empty()) return std::string();
  int size_needed = WideCharToMultiByte(
      CP_UTF8, 0, wstr.data(), static_cast<int>(wstr.size()), nullptr, 0,
      nullptr, nullptr);
  if (size_needed <= 0) return std::string();
  std::string result(size_needed, 0);
  WideCharToMultiByte(CP_UTF8, 0, wstr.data(), static_cast<int>(wstr.size()),
                      result.data(), size_needed, nullptr, nullptr);
  return result;
}

std::wstring ArgumentPayloadParser::Utf8ToWide(const std::string &str) {
  if (str.empty()) return std::wstring();
  int size_needed = MultiByteToWideChar(CP_UTF8, 0, str.data(),
                                        static_cast<int>(str.size()), nullptr,
                                        0);
  if (size_needed <= 0) return std::wstring();
  std::wstring result(size_needed, 0);
  MultiByteToWideChar(CP_UTF8, 0, str.data(), static_cast<int>(str.size()),
                      result.data(), size_needed);
  return result;
}

std::vector<std::string> ArgumentPayloadParser::ReadProcessCommandLineArgs() {
  int argc = 0;
  wchar_t **argv = ::CommandLineToArgvW(::GetCommandLineW(), &argc);
  if (argv == nullptr) {
    return {};
  }
  std::vector<std::string> args;
  // Skip argv[0] which is the executable path.
  for (int i = 1; i < argc; ++i) {
    std::string arg = WideToUtf8(argv[i]);
    if (!arg.empty()) {
      args.push_back(std::move(arg));
    }
  }
  ::LocalFree(argv);
  return args;
}

std::vector<std::string> ArgumentPayloadParser::SplitCopyDataArgs(
    const char *data, size_t length) {
  std::string raw(data, length);
  while (!raw.empty() &&
         (raw.back() == '\0' || raw.back() == '\r' || raw.back() == '\n')) {
    raw.pop_back();
  }
  std::vector<std::string> args;
  size_t start = 0;
  while (start < raw.size()) {
    size_t end = raw.find('\n', start);
    std::string token = raw.substr(
        start, end == std::string::npos ? std::string::npos : end - start);
    if (!token.empty() && token.back() == '\r') {
      token.pop_back();
    }
    if (!token.empty()) {
      args.push_back(std::move(token));
    }
    if (end == std::string::npos) break;
    start = end + 1;
  }
  return args;
}

std::optional<flutter::EncodableMap> ArgumentPayloadParser::BuildPayload(
    const std::vector<std::string> &args) {
  flutter::EncodableList items;
  std::string shared_text;

  for (size_t i = 0; i < args.size(); ++i) {
    const std::string &arg = args[i];
    if (arg.empty()) continue;

    // Ignore internal Flutter/Dart engine flags.
    if (MimeClassifier::StartsWithIgnoreCase(arg, "--dart-flags") ||
        MimeClassifier::StartsWithIgnoreCase(arg, "--observatory-port") ||
        MimeClassifier::StartsWithIgnoreCase(arg, "--vm-service-port") ||
        MimeClassifier::StartsWithIgnoreCase(arg, "--enable-dart-profiling") ||
        MimeClassifier::StartsWithIgnoreCase(arg, "--trace-startup")) {
      continue;
    }

    if (arg == "--text" && i + 1 < args.size()) {
      shared_text = args[++i];
      flutter::EncodableMap item;
      bool is_url = MimeClassifier::IsStrictUrl(shared_text);
      item[flutter::EncodableValue("type")] =
          flutter::EncodableValue(is_url ? "url" : "text");
      item[flutter::EncodableValue("content")] =
          flutter::EncodableValue(shared_text);
      item[flutter::EncodableValue("mimeType")] =
          flutter::EncodableValue(is_url ? "text/uri-list" : "text/plain");
      items.push_back(flutter::EncodableValue(item));
      continue;
    }

    if (MimeClassifier::IsStrictUrl(arg)) {
      flutter::EncodableMap item;
      item[flutter::EncodableValue("type")] = flutter::EncodableValue("url");
      item[flutter::EncodableValue("content")] = flutter::EncodableValue(arg);
      item[flutter::EncodableValue("mimeType")] =
          flutter::EncodableValue("text/uri-list");
      items.push_back(flutter::EncodableValue(item));
      continue;
    }

    std::error_code ec;
    std::filesystem::path fs_path(Utf8ToWide(arg));
    if (std::filesystem::exists(fs_path, ec) &&
        !std::filesystem::is_directory(fs_path, ec)) {
      std::string file_name = WideToUtf8(fs_path.filename().wstring());
      std::string ext = WideToUtf8(fs_path.extension().wstring());
      std::string mime = MimeClassifier::DetectMimeTypeFromExtension(ext);
      std::string item_type = MimeClassifier::ClassifyMimeType(mime);
      auto file_size = std::filesystem::file_size(fs_path, ec);

      flutter::EncodableMap item;
      item[flutter::EncodableValue("type")] =
          flutter::EncodableValue(item_type);
      item[flutter::EncodableValue("content")] =
          flutter::EncodableValue(WideToUtf8(fs_path.wstring()));
      item[flutter::EncodableValue("fileName")] =
          flutter::EncodableValue(file_name);
      item[flutter::EncodableValue("mimeType")] =
          flutter::EncodableValue(mime);
      if (!ec) {
        item[flutter::EncodableValue("fileSize")] =
            flutter::EncodableValue(static_cast<int64_t>(file_size));
      }
      items.push_back(flutter::EncodableValue(item));
    } else if (!MimeClassifier::StartsWithIgnoreCase(arg, "-")) {
      // Treat non-flag argument as shared text if not a local file.
      if (shared_text.empty()) {
        shared_text = arg;
      }
      flutter::EncodableMap item;
      item[flutter::EncodableValue("type")] = flutter::EncodableValue("text");
      item[flutter::EncodableValue("content")] = flutter::EncodableValue(arg);
      item[flutter::EncodableValue("mimeType")] =
          flutter::EncodableValue("text/plain");
      items.push_back(flutter::EncodableValue(item));
    }
  }

  if (items.empty() && shared_text.empty()) {
    return std::nullopt;
  }

  flutter::EncodableMap payload;
  payload[flutter::EncodableValue("items")] = flutter::EncodableValue(items);
  if (!shared_text.empty()) {
    payload[flutter::EncodableValue("text")] =
        flutter::EncodableValue(shared_text);
  }
  return payload;
}

}  // namespace xue_hua_navite_accept_sharing
