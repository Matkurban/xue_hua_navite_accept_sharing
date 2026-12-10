import Foundation

internal enum SharingConstants {
  static let methodChannelName = "xue_hua_navite_accept_sharing"
  static let eventChannelName = "xue_hua_navite_accept_sharing/events"
  static let sharedPayloadKey = "xue_hua_shared_payload"
  static let sharedCacheDirName = "shared_files"
  static let fallbackSharedDirPath = "/tmp/xue_hua_accept_sharing"
  static let fallbackManifestPath = "/tmp/xue_hua_accept_sharing/payload.json"
}
