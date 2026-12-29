## 1.2.0

* iOS: adopt `FlutterSceneLifeCycleDelegate` (`registrar.addSceneDelegate`) for automatic `UIScene` cold-start and multi-file warm-start URL delivery, add URL batch deduplication in `handleOpenURLs` so manual `SceneDelegate` or `AppDelegate` forwarding never stages or emits duplicate files, and remove legacy `UserDefaults.synchronize()` calls.
* macOS: replace `NSApplication.activate(ignoringOtherApps:)` (deprecated in macOS 14.0) with `NSApplication.activate()` on macOS 14+, remove leftover `/tmp/xue_hua_accept_sharing/payload.json` manifests when consuming App Group `UserDefaults` payloads, coalesce duplicate warm-start Share Extension deliveries across `didBecomeActive` and `acceptsharing://` URL wakeup, and remove legacy `UserDefaults.synchronize()` calls.
* Linux: prevent duplicate cold-start share emission on `onSharingReceived` when a unique-instance `GtkApplication` calls `xue_hua_navite_accept_sharing_plugin_dispatch_arguments()` after `/proc/self/cmdline` initialization, and ensure `/tmp/share_test_assets` exists before running Linux C++ file unit tests.
* Web: require `channel == 'xue_hua_navite_accept_sharing'` on global `window.postMessage` listeners so unrelated third-party page messages are ignored, await Service Worker `xue_hua_request_initial_sharing` responses with a bounded handshake timeout before marking initial sharing settled, and buffer warm-start events received before the first `onSharingReceived` listener attaches.
* Windows: resolve `file://` URIs (including percent-encoded paths) as file items in `ArgumentPayloadParser` for parity with Linux and macOS.
* Dart: ignore whitespace-only top-level `text` values in `SharedPayload.fromMap` (and Web payload parsing) so `isEmpty` remains consistent across serialization round-trips.

## 1.1.1

* Windows & Linux: add `PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}"` to `target_include_directories(${PLUGIN_NAME})` in `windows/CMakeLists.txt` and `linux/CMakeLists.txt` so subdirectory sources (`parser/*`, `util/*`) resolve plugin-root relative includes without leaking internal headers via `INTERFACE`.

## 1.1.0

* Web: guard `navigator.serviceWorker` listener registration in insecure or unsupported browser contexts, and prevent warm-start shares from repopulating `_initialPayload` after `clearInitialSharing()`.
* Android: resolve `getInitialSharing()` asynchronously on the serial `ioExecutor` (eliminating main-thread blocking and `CountDownLatch` race conditions), shut down `ioExecutor` and clear event state in `onDetachedFromEngine`, and add atomic sequence prefixes to cached filenames to avoid same-millisecond collisions.
* iOS: prevent duplicate `NotificationCenter` observer registration, continue processing remaining URLs after `acceptsharing://` in `handleOpenURLs`, add UUID prefixes to staged filenames, and run `cleanupTempFiles()` asynchronously off the main thread with error propagation.
* macOS: unify minimum deployment target to macOS 12.0 across `.podspec` and `Package.swift` (removing redundant `macOS 11.0` availability checks), guard warm-start payloads with `!hasLaunched`, deduplicate `NotificationCenter` observers, continue processing remaining URLs after `acceptsharing://`, and run `cleanupTempFiles()` asynchronously with error propagation.
* Windows & Linux: queue warm-start payloads until the Dart event-channel listener attaches, tighten `http(s)://` URL classification, and resolve `-Wunused-parameter` compiler warnings.
* Native: refactor Android, iOS, macOS, Windows, and Linux native implementations into layered subdirectories with one top-level type per file while keeping all public Dart and native entry points backward compatible.
* Example: refactor the example app with `xue_hua_adaptive_sliding_layout`, `signal_wire`, and `xue_hua_file_operations` (including Web `identifier` support for opening shared Blob URLs).

## 1.0.9

* Example: skip desktop ProcessInfo-argv cold_start_* integration tests on iOS/Android; add ios_api_smoke_test and shared_models_integration_test for Simulator coverage.
* Example: fix mojibake comment in plugin_integration_test; set example pubspec version for Flutter tooling.

## 1.0.8

* Android: wait for cold-start intent extraction before `getInitialSharing` returns (avoids racing file copies).
* Android: queue warm-start payloads until the Dart event-channel listener attaches (parity with iOS/macOS).
* Example: briefly retry `getInitialSharing` on startup; add `tooling/android_intent_e2e.sh` for emulator Intent cold/warm coverage (API 28/30/36).

## 1.0.7

* macOS: parse `--text`, file paths, and http(s) URLs from process arguments for cold-start parity with Linux/Windows (`flutter drive -a`, `open App.app --args`).
* macOS/iOS: merge cold-start payloads when the system delivers multiple `openFile` / `openURL` callbacks one-by-one (multi-file shares were previously overwritten).
* iOS: queue warm-start payloads until the Dart event-channel listener attaches (same behavior as macOS), avoiding dropped Share Extension / URL handoffs.
* example: macOS flutter drive E2E coverage for cold start, Share Extension `/tmp` + activation warm start, and Open With while running; fix sandboxed `/tmp` test asset paths.

## 1.0.6

* Example: expand `flutter drive` / `integration_test` coverage for Windows warm-start (second-process handoff via `WM_COPYDATA`), cold-start URL typing, and multi-file cold-start.
* Example: resolve cold-start file drive assets from the system temp directory so the same paths work on Windows and Linux.

## 1.0.5

* Linux: wire `FlEventChannel` listen/cancel handlers and emit warm-start payloads with `fl_event_channel_send`.
* Linux: export `xue_hua_navite_accept_sharing_plugin_dispatch_arguments()` for unique-instance `GtkApplication` command-line forwarding.
* Example (Linux): switch to a unique `GtkApplication` with `G_APPLICATION_HANDLES_COMMAND_LINE` so a later Open with / `--text` activation updates the running window via `onSharingReceived`.
* Example: add `flutter drive` / `integration_test` coverage for cold-start text, cold-start file, warm-start, Clear & Cleanup UI, and Keys for driver targeting.
* Docs: clarify Linux cold-start (`/proc/self/cmdline`) vs warm-start (unique-instance + dispatch) requirements.

## 1.0.4

* Windows example: on startup, register Send to, a file context-menu command, and Open with for the current exe, and forward a later launch to the running window with `WM_COPYDATA`.
* Windows: ignore `WM_COPYDATA` unless `dwData` is `0x58485348`.

## 1.0.3

* Linux: support CMake 4 builds (bump googletest, CMake policy range).

## 1.0.2

* Windows: support CMake 4 / Visual Studio 2026 builds (bump googletest, CMake policy range, include `encodable_value.h`).

## 1.0.1

* Publish the package guide in English as `README.md`, and keep the Simplified Chinese guide as `README.zh-CN.md`.
* Lower the minimum Dart SDK constraint from `^3.13.5` to `^3.13.0`.

## 1.0.0

* Initial stable `1.0.0` release. Receives text, URLs, images, videos, audio, and arbitrary single or multiple files shared by the system or other apps on **Android, iOS, macOS, Windows, Linux, and Web (PWA)**.
* Supports cold-start delivery with `getInitialSharing`, and a live stream with `onSharingReceived` while the app is already running.
* Supports the macOS Share menu extension (Share Extension, `com.apple.share-services`), the Finder Services menu (`NSServices`), Open With, and dropping files onto the Dock icon.
* Provides `clearInitialSharing` to clear a consumed cold-start payload, and `cleanupTempFiles` to delete temporary shared-file copies.
* Ships an AI agent skill inside the package, following the official Dart layout (`skills/xue_hua_navite_accept_sharing-usage/SKILL.md`).
