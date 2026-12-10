import Foundation
import UniformTypeIdentifiers

internal enum MimeClassifier {
  static func detectMimeType(for url: URL) -> String {
    if let resourceValues = try? url.resourceValues(forKeys: [.contentTypeKey]),
       let contentType = resourceValues.contentType,
       let mime = contentType.preferredMIMEType {
      return mime
    }
    let ext = url.pathExtension
    if !ext.isEmpty,
       let utType = UTType(filenameExtension: ext),
       let mime = utType.preferredMIMEType {
      return mime
    }
    return "application/octet-stream"
  }

  static func classifyMimeType(_ mimeType: String) -> String {
    let lower = mimeType.lowercased()
    if lower.hasPrefix("image/") { return "image" }
    if lower.hasPrefix("video/") { return "video" }
    if lower.hasPrefix("audio/") { return "audio" }
    return "file"
  }

  static func buildTextItem(_ text: String, subject: String? = nil) -> [String: Any?] {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let isUrl = !trimmed.contains(" ") &&
      !trimmed.contains("\t") &&
      !trimmed.contains("\r") &&
      !trimmed.contains("\n") &&
      (trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://"))
    return [
      "type": isUrl ? "url" : "text",
      "content": text,
      "mimeType": isUrl ? "text/uri-list" : "text/plain",
      "extra": subject != nil ? ["subject": subject!] : nil,
    ]
  }

  static func resolveFileItem(for url: URL) -> [String: Any?]? {
    let hasScope = url.startAccessingSecurityScopedResource()
    defer {
      if hasScope {
        url.stopAccessingSecurityScopedResource()
      }
    }

    let fileManager = FileManager.default
    let fileName = url.lastPathComponent.isEmpty ? "shared_file" : url.lastPathComponent
    let attrs = try? fileManager.attributesOfItem(atPath: url.path)
    let fileSize = attrs?[.size] as? Int64
    let mimeType = detectMimeType(for: url)
    let itemType = classifyMimeType(mimeType)

    return [
      "type": itemType,
      "content": url.path,
      "fileName": fileName,
      "mimeType": mimeType,
      "fileSize": fileSize,
    ]
  }
}
