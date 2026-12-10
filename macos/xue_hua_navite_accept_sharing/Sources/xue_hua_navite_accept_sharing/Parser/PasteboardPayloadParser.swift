import Cocoa

internal struct PasteboardPayloadParser {
  func parse(from pasteboard: NSPasteboard) -> [String: Any?]? {
    var items: [[String: Any?]] = []
    var sharedText: String?

    let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
    if let fileUrls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL],
       !fileUrls.isEmpty {
      for fileUrl in fileUrls {
        if let item = MimeClassifier.resolveFileItem(for: fileUrl) {
          items.append(item)
        }
      }
    } else if let filenames = pasteboard.propertyList(
      forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")
    ) as? [String] {
      for path in filenames {
        let fileUrl = URL(fileURLWithPath: path)
        if let item = MimeClassifier.resolveFileItem(for: fileUrl) {
          items.append(item)
        }
      }
    }

    if items.isEmpty, let str = pasteboard.string(forType: .string), !str.isEmpty {
      sharedText = str
      items.append(MimeClassifier.buildTextItem(str))
    }

    guard !items.isEmpty else { return nil }
    return [
      "items": items,
      "text": sharedText,
      "subject": nil,
    ]
  }
}
