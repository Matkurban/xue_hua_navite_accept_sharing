import Cocoa
import FlutterMacOS

public class XueHuaNaviteAcceptSharingPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  public static let shared = XueHuaNaviteAcceptSharingPlugin()

  public static let methodChannelName = SharingConstants.methodChannelName
  public static let eventChannelName = SharingConstants.eventChannelName
  public static let sharedPayloadKey = SharingConstants.sharedPayloadKey
  public static let sharedCacheDirName = SharingConstants.sharedCacheDirName

  private let appGroupStore = AppGroupPayloadStore()
  private let urlParser = UrlPayloadParser()
  private let pasteboardParser = PasteboardPayloadParser()
  private let commandLineParser = CommandLinePayloadParser()

  private var eventSink: FlutterEventSink?
  internal var initialPayload: [String: Any?]?
  private var pendingStreamPayloads: [[String: Any?]] = []
  private var hasLaunched = false
  private var isLifecycleObserverRegistered = false
  private var lastHandledKey: String?
  private var lastHandledTimestamp: TimeInterval = 0
  private var lastDeliveredSignature: String?
  private var lastDeliveredTimestamp: TimeInterval = 0

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = XueHuaNaviteAcceptSharingPlugin.shared
    let methodChannel = FlutterMethodChannel(
      name: methodChannelName,
      binaryMessenger: registrar.messenger
    )
    let eventChannel = FlutterEventChannel(
      name: eventChannelName,
      binaryMessenger: registrar.messenger
    )

    registrar.addMethodCallDelegate(instance, channel: methodChannel)
    registrar.addApplicationDelegate(instance)
    eventChannel.setStreamHandler(instance)

    NSApplication.shared.servicesProvider = instance
    NSUpdateDynamicServices()

    if !instance.isLifecycleObserverRegistered {
      NotificationCenter.default.addObserver(
        instance,
        selector: #selector(instance.onAppDidBecomeActive),
        name: NSApplication.didBecomeActiveNotification,
        object: nil
      )
      instance.isLifecycleObserverRegistered = true
    }

    instance.checkAppGroupPayload(isInitial: true)
    // CLI / flutter drive -a parity with Linux & Windows (--text, files, URLs).
    if instance.initialPayload == nil {
      instance.ingestCommandLineArguments(isInitial: true)
    }
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getInitialSharing":
      checkAppGroupPayload(isInitial: true)
      hasLaunched = true
      result(initialPayload)
    case "clearInitialSharing":
      initialPayload = nil
      lastHandledKey = nil
      lastHandledTimestamp = 0
      lastDeliveredSignature = nil
      lastDeliveredTimestamp = 0
      appGroupStore.clearPayload()
      result(nil)
    case "cleanupTempFiles":
      DispatchQueue.global(qos: .utility).async { [weak self] in
        let ok = self?.appGroupStore.cleanupTemporaryFiles() ?? true
        DispatchQueue.main.async {
          if ok {
            result(nil)
          } else {
            result(
              FlutterError(
                code: "CLEANUP_ERROR",
                message: "Failed to clean up temporary shared files.",
                details: nil
              )
            )
          }
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  public func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    self.eventSink = events
    if !pendingStreamPayloads.isEmpty {
      let queued = pendingStreamPayloads
      pendingStreamPayloads.removeAll()
      DispatchQueue.main.async {
        for item in queued {
          events(item)
        }
      }
    }
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    return nil
  }

  // MARK: - FlutterAppLifecycleDelegate

  /// Swift import of `-[FlutterAppLifecycleDelegate handleOpenURLs:]`.
  @discardableResult
  public func handleOpen(_ urls: [URL]) -> Bool {
    return handleOpen(urls, isInitial: nil)
  }

  @objc private func onAppDidBecomeActive() {
    checkAppGroupPayload(isInitial: !hasLaunched)
  }

  /// Handles macOS Finder context menu / "Services" (`NSServices`) pasteboard sharing.
  @objc public func handleSharingService(
    _ pboard: NSPasteboard,
    userData: String?,
    error: AutoreleasingUnsafeMutablePointer<NSString?>
  ) {
    guard let payload = pasteboardParser.parse(from: pboard) else { return }
    if #available(macOS 14.0, *) {
      NSApplication.shared.activate()
    } else {
      NSApplication.shared.activate(ignoringOtherApps: true)
    }
    deliverPayload(payload, isInitial: !hasLaunched)
  }

  /// Call this method from your macOS `AppDelegate.application(_:open:)` or
  /// `application(_:openFiles:)` to forward opened files and URLs to the plugin.
  /// Pass `isInitial` when the caller knows whether this is a cold-start payload.
  @discardableResult
  public func handleOpen(_ urls: [URL], isInitial: Bool?) -> Bool {
    guard !urls.isEmpty else {
      return false
    }
    let dedupKey = urls.map { $0.standardized.absoluteString }.sorted().joined(separator: "|")
    let now = Date().timeIntervalSince1970
    if dedupKey == lastHandledKey && (now - lastHandledTimestamp) < 0.4 {
      return true
    }
    lastHandledKey = dedupKey
    lastHandledTimestamp = now

    let treatAsInitial = isInitial ?? !hasLaunched
    var items: [[String: Any?]] = []
    var handledCustomScheme = false

    for url in urls {
      if urlParser.isCustomShareScheme(url) {
        if let queryPayload = urlParser.decodePayload(from: url) {
          appGroupStore.clearPayload()
          deliverPayload(queryPayload, isInitial: treatAsInitial)
        } else {
          checkAppGroupPayload(isInitial: treatAsInitial)
        }
        handledCustomScheme = true
        continue
      }

      if let item = urlParser.parseItem(from: url) {
        items.append(item)
      }
    }

    guard !items.isEmpty else {
      return handledCustomScheme
    }

    let payload: [String: Any?] = [
      "items": items,
      "text": nil,
      "subject": nil,
    ]
    deliverPayload(payload, isInitial: treatAsInitial)
    return true
  }

  public func resolveAppGroupId() -> String {
    return appGroupStore.resolveAppGroupId()
  }

  public func checkAppGroupPayload(isInitial: Bool) {
    guard let payload = appGroupStore.consumePayload() else {
      return
    }
    deliverPayload(payload, isInitial: isInitial)
  }

  internal func deliverPayload(_ payload: [String: Any?], isInitial: Bool) {
    if isInitial && !hasLaunched {
      // macOS may call application(_:openFile:) once per path on cold start;
      // merge so multi-file Open With / argv shares are not overwritten.
      if let existing = initialPayload {
        initialPayload = Self.mergePayloads(existing, payload)
      } else {
        initialPayload = payload
      }
    } else {
      // Coalesce dual Share Extension wakeup paths (didBecomeActive consuming
      // App Group / /tmp manifest + acceptsharing://?payload= URL delivery).
      let signature = Self.payloadSignature(payload)
      let now = Date().timeIntervalSince1970
      if signature == lastDeliveredSignature && (now - lastDeliveredTimestamp) < 1.0 {
        return
      }
      lastDeliveredSignature = signature
      lastDeliveredTimestamp = now

      if initialPayload == nil && !hasLaunched {
        initialPayload = payload
      }
      DispatchQueue.main.async { [weak self] in
        guard let self = self else { return }
        if let sink = self.eventSink {
          sink(payload)
        } else {
          self.pendingStreamPayloads.append(payload)
        }
      }
    }
  }

  private static func payloadSignature(_ payload: [String: Any?]) -> String {
    let text = (payload["text"] as? String) ?? ""
    let subject = (payload["subject"] as? String) ?? ""
    var itemKeys: [String] = []
    if let items = payload["items"] as? [[String: Any?]] {
      itemKeys = items.map { item in
        let type = (item["type"] as? String) ?? ""
        let content = (item["content"] as? String) ?? ""
        return "\(type):\(content)"
      }
    } else if let items = payload["items"] as? [[String: Any]] {
      itemKeys = items.map { item in
        let type = (item["type"] as? String) ?? ""
        let content = (item["content"] as? String) ?? ""
        return "\(type):\(content)"
      }
    }
    return "\(text)|\(subject)|\(itemKeys.sorted().joined(separator: ";"))"
  }

  /// Merges two payloads by appending items and de-duplicating on `content`.
  internal static func mergePayloads(
    _ left: [String: Any?],
    _ right: [String: Any?]
  ) -> [String: Any?] {
    return PayloadMerger.merge(left, right)
  }

  internal func buildTextItem(_ text: String, subject: String? = nil) -> [String: Any?] {
    return MimeClassifier.buildTextItem(text, subject: subject)
  }

  public static func detectMimeType(for url: URL) -> String {
    return MimeClassifier.detectMimeType(for: url)
  }

  public static func classifyMimeType(_ mimeType: String) -> String {
    return MimeClassifier.classifyMimeType(mimeType)
  }

  /// Parses ProcessInfo arguments for `--text`, http(s) URLs, and existing files.
  /// Skips the executable and Flutter/engine internal flags. Used for cold-start
  /// via `flutter drive -a` / `open App.app --args`, matching Linux/Windows.
  @discardableResult
  public func ingestCommandLineArguments(isInitial: Bool) -> Bool {
    let args = Array(ProcessInfo.processInfo.arguments.dropFirst())
    guard let payload = commandLineParser.parse(arguments: args) else {
      return false
    }
    deliverPayload(payload, isInitial: isInitial)
    return true
  }
}
