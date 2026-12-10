import Foundation

internal struct CommandLinePayloadParser {
  func parse(arguments: [String]) -> [String: Any?]? {
    guard !arguments.isEmpty else { return nil }

    var items: [[String: Any?]] = []
    var sharedText: String?
    var i = 0
    while i < arguments.count {
      let arg = arguments[i]
      if arg.isEmpty {
        i += 1
        continue
      }

      // Ignore Flutter / Dart VM / tooling flags.
      if arg.hasPrefix("--dart-") ||
          arg.hasPrefix("--observatory") ||
          arg.hasPrefix("--vm-service") ||
          arg.hasPrefix("--enable-") ||
          arg.hasPrefix("--disable-") ||
          arg.hasPrefix("--trace-") ||
          arg == "--verbose" ||
          arg == "-v" ||
          arg.hasPrefix("--device-") ||
          arg.hasPrefix("--software") ||
          arg.hasPrefix("-NS") ||
          arg.hasPrefix("-Apple") {
        i += 1
        continue
      }

      if arg == "--text", i + 1 < arguments.count {
        i += 1
        let value = arguments[i]
        if sharedText == nil { sharedText = value }
        items.append(MimeClassifier.buildTextItem(value))
        i += 1
        continue
      }

      if arg.hasPrefix("--") {
        i += 1
        continue
      }

      if arg.lowercased().hasPrefix("http://") || arg.lowercased().hasPrefix("https://") {
        items.append([
          "type": "url",
          "content": arg,
          "mimeType": "text/uri-list",
        ])
        if sharedText == nil { sharedText = arg }
        i += 1
        continue
      }

      if arg.lowercased().hasPrefix("file://"),
         let url = URL(string: arg), url.isFileURL,
         let item = MimeClassifier.resolveFileItem(for: url) {
        items.append(item)
        i += 1
        continue
      }

      var isDirectory: ObjCBool = false
      if FileManager.default.fileExists(atPath: arg, isDirectory: &isDirectory),
         !isDirectory.boolValue,
         let item = MimeClassifier.resolveFileItem(for: URL(fileURLWithPath: arg)) {
        items.append(item)
        i += 1
        continue
      }

      // Unrecognized non-flag token: treat as shared text (Linux/Windows parity).
      if sharedText == nil { sharedText = arg }
      items.append(MimeClassifier.buildTextItem(arg))
      i += 1
    }

    guard !items.isEmpty else { return nil }
    return [
      "items": items,
      "text": sharedText,
      "subject": nil,
    ]
  }
}
