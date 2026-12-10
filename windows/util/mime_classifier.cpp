#include "util/mime_classifier.h"

#include <algorithm>
#include <cctype>

namespace xue_hua_navite_accept_sharing {

std::string MimeClassifier::ToLower(std::string value) {
  std::transform(
      value.begin(), value.end(), value.begin(),
      [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
  return value;
}

bool MimeClassifier::StartsWithIgnoreCase(const std::string &str,
                                          const std::string &prefix) {
  if (str.size() < prefix.size()) return false;
  return ToLower(str.substr(0, prefix.size())) == ToLower(prefix);
}

bool MimeClassifier::IsStrictUrl(const std::string &text) {
  size_t start = text.find_first_not_of(" \t\r\n");
  if (start == std::string::npos) return false;
  size_t end = text.find_last_not_of(" \t\r\n");
  std::string trimmed = text.substr(start, end - start + 1);
  if (trimmed.find_first_of(" \t\r\n") != std::string::npos) {
    return false;
  }
  return StartsWithIgnoreCase(trimmed, "http://") ||
         StartsWithIgnoreCase(trimmed, "https://");
}

std::string MimeClassifier::DetectMimeTypeFromExtension(
    const std::string &ext_with_dot) {
  std::string ext = ToLower(ext_with_dot);
  if (ext == ".png") return "image/png";
  if (ext == ".jpg" || ext == ".jpeg") return "image/jpeg";
  if (ext == ".gif") return "image/gif";
  if (ext == ".webp") return "image/webp";
  if (ext == ".bmp") return "image/bmp";
  if (ext == ".svg") return "image/svg+xml";
  if (ext == ".mp4") return "video/mp4";
  if (ext == ".mov") return "video/quicktime";
  if (ext == ".mkv") return "video/x-matroska";
  if (ext == ".avi") return "video/x-msvideo";
  if (ext == ".webm") return "video/webm";
  if (ext == ".mp3") return "audio/mpeg";
  if (ext == ".wav") return "audio/wav";
  if (ext == ".ogg") return "audio/ogg";
  if (ext == ".m4a") return "audio/mp4";
  if (ext == ".flac") return "audio/flac";
  if (ext == ".pdf") return "application/pdf";
  if (ext == ".zip") return "application/zip";
  if (ext == ".json") return "application/json";
  if (ext == ".txt" || ext == ".md" || ext == ".csv" || ext == ".log") {
    return "text/plain";
  }
  return "application/octet-stream";
}

std::string MimeClassifier::ClassifyMimeType(const std::string &mime) {
  if (StartsWithIgnoreCase(mime, "image/")) return "image";
  if (StartsWithIgnoreCase(mime, "video/")) return "video";
  if (StartsWithIgnoreCase(mime, "audio/")) return "audio";
  return "file";
}

}  // namespace xue_hua_navite_accept_sharing
