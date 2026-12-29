import Foundation

internal final class AppGroupPayloadStore {
  func resolveAppGroupId() -> String {
    if let configured = Bundle.main.object(forInfoDictionaryKey: "AppGroupId") as? String,
       !configured.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return configured.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    let bundleId = Bundle.main.bundleIdentifier ?? "com.example.app"
    return "group.\(bundleId)"
  }

  func consumePayload() -> [String: Any?]? {
    let appGroupId = resolveAppGroupId()
    let sharedManifestURL = URL(fileURLWithPath: SharingConstants.fallbackManifestPath)

    if let userDefaults = UserDefaults(suiteName: appGroupId),
       let rawPayload = userDefaults.dictionary(forKey: SharingConstants.sharedPayloadKey) {
      userDefaults.removeObject(forKey: SharingConstants.sharedPayloadKey)
      // Remove any dual-written fallback manifest so subsequent checks do not
      // re-deliver the same Share Extension payload.
      try? FileManager.default.removeItem(at: sharedManifestURL)

      var payload: [String: Any?] = [:]
      for (k, v) in rawPayload {
        payload[k] = v
      }
      return payload
    }

    if FileManager.default.fileExists(atPath: sharedManifestURL.path),
       let data = try? Data(contentsOf: sharedManifestURL),
       let rawPayload = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
      try? FileManager.default.removeItem(at: sharedManifestURL)
      var payload: [String: Any?] = [:]
      for (k, v) in rawPayload {
        payload[k] = v
      }
      return payload
    }

    return nil
  }

  func clearPayload() {
    let appGroupId = resolveAppGroupId()
    if let userDefaults = UserDefaults(suiteName: appGroupId) {
      userDefaults.removeObject(forKey: SharingConstants.sharedPayloadKey)
    }
    let sharedManifestURL = URL(fileURLWithPath: SharingConstants.fallbackManifestPath)
    try? FileManager.default.removeItem(at: sharedManifestURL)
  }

  func cleanupTemporaryFiles() -> Bool {
    let fileManager = FileManager.default
    var success = true

    let cacheDir = fileManager.temporaryDirectory.appendingPathComponent(
      SharingConstants.sharedCacheDirName,
      isDirectory: true
    )
    if fileManager.fileExists(atPath: cacheDir.path) {
      do {
        try fileManager.removeItem(at: cacheDir)
      } catch {
        success = false
      }
    }

    let fallbackSharedDir = URL(
      fileURLWithPath: SharingConstants.fallbackSharedDirPath,
      isDirectory: true
    )
    if fileManager.fileExists(atPath: fallbackSharedDir.path) {
      do {
        try fileManager.removeItem(at: fallbackSharedDir)
      } catch {
        success = false
      }
    }

    let appGroupId = resolveAppGroupId()
    if let groupURL = fileManager.containerURL(forSecurityApplicationGroupIdentifier: appGroupId) {
      let groupSharedDir = groupURL.appendingPathComponent(
        SharingConstants.sharedCacheDirName,
        isDirectory: true
      )
      if fileManager.fileExists(atPath: groupSharedDir.path) {
        do {
          try fileManager.removeItem(at: groupSharedDir)
        } catch {
          success = false
        }
      }
    }

    return success
  }
}
