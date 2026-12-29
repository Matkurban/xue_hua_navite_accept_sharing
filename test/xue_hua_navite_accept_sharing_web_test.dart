@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;
import 'package:xue_hua_navite_accept_sharing/xue_hua_navite_accept_sharing.dart';
import 'package:xue_hua_navite_accept_sharing/xue_hua_navite_accept_sharing_web.dart';

void main() {
  test('ignores window.postMessage without explicit plugin channel and accepts matching channel', () async {
    final plugin = XueHuaNaviteAcceptSharingWeb();
    await plugin.clearInitialSharing();

    final received = <SharedPayload>[];
    final sub = plugin.onSharingReceived.listen(received.add);
    addTearDown(sub.cancel);

    // Unrelated third-party window.postMessage without 'channel' must be ignored.
    web.window.postMessage(
      <String, Object?>{'text': 'unrelated-third-party-message'}.jsify(),
      '*'.toJS,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(received, isEmpty);

    // Matching plugin channel message must be delivered.
    web.window.postMessage(
      <String, Object?>{
        'channel': 'xue_hua_navite_accept_sharing',
        'text': 'https://flutter.dev/web-share',
      }.jsify(),
      '*'.toJS,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(received, hasLength(1));
    expect(received.single.items.single.type, SharedItemType.url);
    expect(
      received.single.items.single.content,
      'https://flutter.dev/web-share',
    );
  });

  test('buffers warm-start payloads sent before onSharingReceived listener attaches', () async {
    final plugin = XueHuaNaviteAcceptSharingWeb();
    await plugin.clearInitialSharing();

    web.window.postMessage(
      <String, Object?>{
        'channel': 'xue_hua_navite_accept_sharing',
        'text': 'queued-before-listener',
      }.jsify(),
      '*'.toJS,
    );
    await Future<void>.delayed(const Duration(milliseconds: 30));

    final completer = Completer<SharedPayload>();
    final sub = plugin.onSharingReceived.listen((payload) {
      if (!completer.isCompleted) {
        completer.complete(payload);
      }
    });
    addTearDown(sub.cancel);

    final delivered = await completer.future.timeout(
      const Duration(seconds: 2),
    );
    expect(delivered.text, 'queued-before-listener');
    expect(await plugin.getInitialSharing(), isNull);
  });
}
