import Foundation

internal struct UrlPayloadParser {
  func isCustomShareScheme(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased() else { return false }
    return scheme.hasPrefix("acceptsharing")
  }

  func decodePayload(from url: URL) -> [String: Any?]? {
    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
          let queryItems = components.queryItems,
          let base64Str = queryItems.first(where: { $0.name == "payload" })?.value,
          let data = Data(base64Encoded: base64Str),
          let jsonObj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return nil
    }
    var result: [String: Any?] = [:]
    for (k, v) in jsonObj {
      result[k] = v
    }
    return result
  }

  func parseItem(from url: URL) -> [String: Any?]? {
    if url.isFileURL {
      return MimeClassifier.resolveFileItem(for: url)
    }
    if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
      return [
        "type": "url",
        "content": url.absoluteString,
        "mimeType": "text/uri-list",
      ]
    }
    return nil
  }
}
