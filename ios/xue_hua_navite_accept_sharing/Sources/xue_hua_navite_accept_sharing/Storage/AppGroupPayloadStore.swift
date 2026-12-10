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
    guard let userDefaults = UserDefaults(suiteName: appGroupId),
          let rawPayload = userDefaults.dictionary(forKey: SharingConstants.sharedPayloadKey) else {
      return nil
    }

    userDefaults.removeObject(forKey: SharingConstants.sharedPayloadKey)
    userDefaults.synchronize()

    var payload: [String: Any?] = [:]
    for (k, v) in rawPayload {
      payload[k] = v
    }
    return payload
  }

  func clearPayload() {
    let appGroupId = resolveAppGroupId()
    guard let userDefaults = UserDefaults(suiteName: appGroupId) else { return }
    userDefaults.removeObject(forKey: SharingConstants.sharedPayloadKey)
    userDefaults.synchronize()
  }
}
