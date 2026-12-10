import Foundation

internal struct SharingUrlParser {
  private let fileStager: SharedFileStager

  init(fileStager: SharedFileStager) {
    self.fileStager = fileStager
  }

  func isCustomShareScheme(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased() else { return false }
    return scheme.hasPrefix("acceptsharing")
  }

  func parseItems(from url: URL) -> [[String: Any?]] {
    if url.isFileURL {
      if let item = fileStager.resolveFileURL(url) {
        return [item]
      }
      return []
    }

    if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
      return [[
        "type": "url",
        "content": url.absoluteString,
        "mimeType": "text/uri-list",
      ]]
    }

    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
          let queryItems = components.queryItems,
          !queryItems.isEmpty else {
      return []
    }

    var items: [[String: Any?]] = []
    let text = queryItems.first(where: { $0.name == "text" })?.value
    let sharedUrl = queryItems.first(where: { $0.name == "url" })?.value
    let subject = queryItems.first(where: { $0.name == "subject" || $0.name == "title" })?.value

    if let sharedUrl = sharedUrl, !sharedUrl.isEmpty {
      items.append([
        "type": "url",
        "content": sharedUrl,
        "mimeType": "text/uri-list",
        "extra": subject != nil ? ["subject": subject!] : nil,
      ])
    }
    if let text = text, !text.isEmpty {
      items.append(MimeClassifier.buildTextItem(text, subject: subject))
    }
    return items
  }
}
