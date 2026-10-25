@Tags(['android'])
@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final mediaProjection = [
    'uses-permission#android.permission.FOREGROUND_SERVICE',
    'uses-permission#android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION',
    'service#io.swipelab.ux.screen.ScreenShareService',
    'service#io.swipelab.ux.AudioProjectionService',
  ].map((element) => RegExp('^${RegExp.escape(element)}\$', multiLine: true));

  setUpAll(() async {
    final config = await Process.run('flutter', [
      'build',
      'apk',
      '--config-only',
    ], workingDirectory: 'example');
    expect(config.exitCode, 0, reason: '${config.stdout}${config.stderr}');
  });

  /// Merges the example app's manifest for each of [buildTypes], answering
  /// the merger report of each.
  Future<List<String>> merge(
    List<String> buildTypes, [
    List<String> properties = const [],
  ]) async {
    final gradle = await Process.run('./gradlew', [
      for (final type in buildTypes)
        ':app:process${type[0].toUpperCase()}${type.substring(1)}Manifest',
      ...properties,
    ], workingDirectory: 'example/android');
    expect(gradle.exitCode, 0, reason: '${gradle.stdout}${gradle.stderr}');
    return [
      for (final type in buildTypes)
        File('example/build/app/outputs/logs/manifest-merger-$type-report.txt')
            .readAsStringSync(),
    ];
  }

  test('an app whose pubspec sets ux: enable_media_projection merges the '
      'media projection services, in a build type Flutter adds too', () async {
    for (final report in await merge(['release', 'profile'])) {
      for (final element in mediaProjection) {
        expect(report, contains(element));
      }
    }
  });

  test('an app without the opt-in merges no media projection service or '
      'permission, and keeps the notifications permission', () async {
    final [report] = await merge(
      ['release'],
      ['-Pux.enable_media_projection=false'],
    );
    for (final element in mediaProjection) {
      expect(report, isNot(contains(element)));
    }
    expect(
      report,
      contains(
        RegExp(
          r'^uses-permission#android\.permission\.POST_NOTIFICATIONS$',
          multiLine: true,
        ),
      ),
    );
  });
}
