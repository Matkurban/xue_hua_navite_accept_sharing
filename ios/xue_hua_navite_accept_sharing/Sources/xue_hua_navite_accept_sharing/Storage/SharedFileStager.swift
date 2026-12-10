import Foundation

internal final class SharedFileStager {
  func resolveFileURL(_ url: URL) -> [String: Any?]? {
    let hasScope = url.startAccessingSecurityScopedResource()
    defer {
      if hasScope {
        url.stopAccessingSecurityScopedResource()
      }
    }

    let fileManager = FileManager.default
    let cacheDir = fileManager.temporaryDirectory.appendingPathComponent(
      SharingConstants.sharedCacheDirName,
      isDirectory: true
    )
    do {
      if !fileManager.fileExists(atPath: cacheDir.path) {
        try fileManager.createDirectory(at: cacheDir, withIntermediateDirectories: true)
      }
      let fileName = url.lastPathComponent.isEmpty ? "shared_file" : url.lastPathComponent
      let uniqueName = "\(Int(Date().timeIntervalSince1970 * 1000))_\(UUID().uuidString)_\(fileName)"
      let destURL = cacheDir.appendingPathComponent(uniqueName)
      try fileManager.copyItem(at: url, to: destURL)

      let attrs = try? fileManager.attributesOfItem(atPath: destURL.path)
      let fileSize = attrs?[.size] as? Int64
      let mimeType = MimeClassifier.detectMimeType(for: destURL)
      let itemType = MimeClassifier.classifyMimeType(mimeType)

      return [
        "type": itemType,
        "content": destURL.path,
        "fileName": fileName,
        "mimeType": mimeType,
        "fileSize": fileSize,
      ]
    } catch {
      return nil
    }
  }

  func cleanupTemporaryFiles(appGroupId: String) -> Bool {
    let fileManager = FileManager.default
    let cacheDir = fileManager.temporaryDirectory.appendingPathComponent(
      SharingConstants.sharedCacheDirName,
      isDirectory: true
    )
    var success = true
    if fileManager.fileExists(atPath: cacheDir.path) {
      do {
        try fileManager.removeItem(at: cacheDir)
      } catch {
        success = false
      }
    }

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
