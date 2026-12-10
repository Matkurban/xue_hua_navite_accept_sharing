import Foundation

internal enum PayloadMerger {
  static func merge(
    _ left: [String: Any?],
    _ right: [String: Any?]
  ) -> [String: Any?] {
    var items: [[String: Any?]] = []
    if let leftItems = left["items"] as? [[String: Any?]] {
      items.append(contentsOf: leftItems)
    } else if let leftItems = left["items"] as? [[String: Any]] {
      items.append(contentsOf: leftItems.map { dict in
        var out: [String: Any?] = [:]
        for (k, v) in dict { out[k] = v }
        return out
      })
    }
    if let rightItems = right["items"] as? [[String: Any?]] {
      items.append(contentsOf: rightItems)
    } else if let rightItems = right["items"] as? [[String: Any]] {
      items.append(contentsOf: rightItems.map { dict in
        var out: [String: Any?] = [:]
        for (k, v) in dict { out[k] = v }
        return out
      })
    }

    var seen = Set<String>()
    var unique: [[String: Any?]] = []
    for item in items {
      let key = (item["content"] as? String) ?? String(describing: item)
      if seen.insert(key).inserted {
        unique.append(item)
      }
    }

    let text = (left["text"] as? String) ?? (right["text"] as? String)
    let subject = (left["subject"] as? String) ?? (right["subject"] as? String)
    return [
      "items": unique,
      "text": text,
      "subject": subject,
    ]
  }
}
