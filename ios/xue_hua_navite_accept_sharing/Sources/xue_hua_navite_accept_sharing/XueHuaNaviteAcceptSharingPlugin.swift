import Flutter
import UIKit

public class XueHuaNaviteAcceptSharingPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  public static let shared = XueHuaNaviteAcceptSharingPlugin()

  public static let methodChannelName = SharingConstants.methodChannelName
  public static let eventChannelName = SharingConstants.eventChannelName
  public static let sharedPayloadKey = SharingConstants.sharedPayloadKey
  public static let sharedCacheDirName = SharingConstants.sharedCacheDirName

  private let appGroupStore = AppGroupPayloadStore()
  private let fileStager = SharedFileStager()
  private lazy var urlParser = SharingUrlParser(fileStager: fileStager)

  private var eventSink: FlutterEventSink?
  internal var initialPayload: [String: Any?]?
  private var pendingStreamPayloads: [[String: Any?]] = []
  private var hasLaunched = false
  private var isLifecycleObserverRegistered = false

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = XueHuaNaviteAcceptSharingPlugin.shared
    let methodChannel = FlutterMethodChannel(
      name: methodChannelName,
      binaryMessenger: registrar.messenger()
    )
    let eventChannel = FlutterEventChannel(
      name: eventChannelName,
      binaryMessenger: registrar.messenger()
    )

    registrar.addMethodCallDelegate(instance, channel: methodChannel)
    eventChannel.setStreamHandler(instance)
    registrar.addApplicationDelegate(instance)

    if !instance.isLifecycleObserverRegistered {
      NotificationCenter.default.addObserver(
        instance,
        selector: #selector(instance.onAppDidBecomeActive),
        name: UIApplication.didBecomeActiveNotification,
        object: nil
      )
      instance.isLifecycleObserverRegistered = true
    }

    // Check if an App Group payload was deposited prior to engine initialization.
    instance.checkAppGroupPayload(isInitial: true)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getInitialSharing":
      checkAppGroupPayload(isInitial: true)
      hasLaunched = true
      result(initialPayload)
    case "clearInitialSharing":
      initialPayload = nil
      appGroupStore.clearPayload()
      result(nil)
    case "cleanupTempFiles":
      let appGroupId = appGroupStore.resolveAppGroupId()
      DispatchQueue.global(qos: .utility).async { [weak self] in
        let ok = self?.fileStager.cleanupTemporaryFiles(appGroupId: appGroupId) ?? true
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

  @objc private func onAppDidBecomeActive() {
    checkAppGroupPayload(isInitial: !hasLaunched)
  }

  // MARK: - UIApplicationDelegate URL Handling

  public func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [AnyHashable: Any] = [:]
  ) -> Bool {
    if let url = launchOptions[UIApplication.LaunchOptionsKey.url] as? URL {
      _ = handleOpenURLs([url], isInitial: true)
    }
    checkAppGroupPayload(isInitial: true)
    return true
  }

  public func application(
    _ application: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    return handleOpenURLs([url], isInitial: !hasLaunched)
  }

  /// Public entry point that can also be called from `SceneDelegate.scene(_:openURLContexts:)`
  /// when using `UISceneDelegate` / `FlutterSceneDelegate`.
  @discardableResult
  public func handleOpenURLs(_ urls: [URL], isInitial: Bool = false) -> Bool {
    var handledItems: [[String: Any?]] = []
    var handledCustomScheme = false

    for url in urls {
      if urlParser.isCustomShareScheme(url) {
        checkAppGroupPayload(isInitial: isInitial)
        handledCustomScheme = true
        continue
      }

      handledItems.append(contentsOf: urlParser.parseItems(from: url))
    }

    guard !handledItems.isEmpty else {
      return handledCustomScheme
    }

    let payload: [String: Any?] = [
      "items": handledItems,
      "text": nil,
      "subject": nil,
    ]
    deliverPayload(payload, isInitial: isInitial)
    return true
  }

  // MARK: - App Group Share Extension Support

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
      // Multiple cold-start openURL / document callbacks can arrive one-by-one.
      if let existing = initialPayload {
        initialPayload = Self.mergePayloads(existing, payload)
      } else {
        initialPayload = payload
      }
    } else {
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
}
