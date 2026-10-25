import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ux/audio.dart';
import 'package:ux/screen_sources.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The build's ux.enable_media_projection, which the example's pubspec sets.
  const optedIn = bool.fromEnvironment(
    'ux.enable_media_projection',
    defaultValue: true,
  );
  final android = Platform.isAndroid;

  final screen = XScreenSourcesBackend.instance;
  final audio = XAudioCapture.instance;

  Future<Set<XAudioSourceKind>> audioKinds() async => {
    for (final source in await audio.sources()) source.kind,
  };

  testWidgets('an app that opts in can share its screen and capture playback', (
    tester,
  ) async {
    expect(await screen.available(), isTrue);
    expect(await audioKinds(), contains(XAudioSourceKind.playback));
  }, skip: !android || !optedIn);

  testWidgets('without the opt-in, screen sharing is unavailable and '
      'startShare answers unsupported', (tester) async {
    expect(await screen.available(), isFalse);
    await expectLater(
      screen.startShare(notificationTitle: 'ux'),
      throwsA(
        isA<XScreenSourcesException>().having(
          (e) => e.code,
          'code',
          'unsupported',
        ),
      ),
    );
  }, skip: !android || optedIn);

  testWidgets('without the opt-in, no playback is listed and starting it '
      'answers unknown_source', (tester) async {
    expect(await audioKinds(), isNot(contains(XAudioSourceKind.playback)));
    await expectLater(
      audio.start(sourceId: 'playback'),
      throwsA(
        isA<XAudioCaptureException>().having(
          (e) => e.code,
          'code',
          'unknown_source',
        ),
      ),
    );
  }, skip: !android || optedIn);
}
