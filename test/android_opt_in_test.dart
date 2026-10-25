@Tags(['android'])
@Timeout(Duration(minutes: 10))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  RegExp element(String key) =>
      RegExp('^${RegExp.escape(key)}\$', multiLine: true);
  final mediaProjection = [
    'uses-permission#android.permission.FOREGROUND_SERVICE',
    'uses-permission#android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION',
    'service#io.swipelab.ux.screen.ScreenShareService',
    'service#io.swipelab.ux.AudioProjectionService',
  ].map(element);
  final photos = element(
    'uses-permission#android.permission.READ_MEDIA_IMAGES',
  );
  final videos = element('uses-permission#android.permission.READ_MEDIA_VIDEO');
  final eitherKind = [
    'uses-permission#android.permission.READ_MEDIA_VISUAL_USER_SELECTED',
    'uses-permission#android.permission.READ_EXTERNAL_STORAGE',
  ].map(element);

  setUpAll(() async {
    final config = await Process.run('flutter', [
      'build',
      'apk',
      '--config-only',
    ], workingDirectory: 'example');
    expect(config.exitCode, 0, reason: '${config.stdout}${config.stderr}');
  });

  /// Merges the example app's manifest for each of [buildTypes] in a build
  /// that cleans first, answering the merger report of each.
  Future<List<String>> merge(
    List<String> buildTypes, [
    List<String> properties = const [],
  ]) async {
    final gradle = await Process.run('./gradlew', [
      'clean',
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

  test('an app that opts in to photos alone merges READ_MEDIA_IMAGES with '
      'partial access and READ_EXTERNAL_STORAGE through Android 12, no '
      'READ_MEDIA_VIDEO, beside its media projection', () async {
    final [report] = await merge(
      ['release'],
      ['-Pux.enable_gallery_photos=true'],
    );
    expect(report, contains(photos));
    expect(report, isNot(contains(videos)));
    for (final element in [...eitherKind, ...mediaProjection]) {
      expect(report, contains(element));
    }
    expect(
      File(
        'example/build/app/intermediates/merged_manifests/release/'
        'processReleaseManifest/AndroidManifest.xml',
      ).readAsStringSync(),
      contains(
        RegExp(
          r'android:name="android\.permission\.READ_EXTERNAL_STORAGE"\s+'
          r'android:maxSdkVersion="32"',
        ),
      ),
    );
  });

  test('an app that opts in to photos and videos merges READ_MEDIA_IMAGES '
      'and READ_MEDIA_VIDEO', () async {
    final [report] = await merge(
      ['release'],
      ['-Pux.enable_gallery_photos=true', '-Pux.enable_gallery_videos=true'],
    );
    expect(report, contains(photos));
    expect(report, contains(videos));
  });

  test('an app that opts in to no media kind merges no gallery '
      'permission', () async {
    final [report] = await merge(['release']);
    for (final element in [photos, videos, ...eitherKind]) {
      expect(report, isNot(contains(element)));
    }
  });

  const device = String.fromEnvironment('ANDROID_DEVICE');
  final skip = device.isEmpty
      ? 'Set --dart-define=ANDROID_DEVICE to an Android 13+ device id to run'
      : false;

  Future<void> adb(List<String> arguments) async {
    final run = await Process.run('adb', ['-s', device, ...arguments]);
    expect(run.exitCode, 0, reason: '${run.stdout}${run.stderr}');
  }

  for (final optedIn in [true, false]) {
    test('on a device, the capture APIs answer as an app '
        '${optedIn ? 'that opts in' : 'without the opt-in'}', () async {
      final drive = await Process.run('flutter', [
        'drive',
        '--driver=test_driver/integration_test.dart',
        '--target=integration_test/media_projection_test.dart',
        '--device-id=$device',
        '--android-project-arg=ux.enable_media_projection=$optedIn',
        '--dart-define=ux.enable_media_projection=$optedIn',
      ], workingDirectory: 'example');
      expect(drive.exitCode, 0, reason: '${drive.stdout}${drive.stderr}');
    }, skip: skip);
  }

  for (final optedIn in [true, false]) {
    test(
      'on a device, the gallery answers as an app that opts in to '
      '${optedIn ? 'photos alone, holding READ_MEDIA_IMAGES' : 'no media kind'}',
      () async {
        const target = 'integration_test/gallery_test.dart';
        final build = await Process.run('flutter', [
          'build',
          'apk',
          '--debug',
          '--target=$target',
          '--android-project-arg=ux.enable_gallery_photos=$optedIn',
          '--dart-define=ux.enable_gallery_photos=$optedIn',
        ], workingDirectory: 'example');
        expect(build.exitCode, 0, reason: '${build.stdout}${build.stderr}');
        const apk = 'build/app/outputs/flutter-apk/app-debug.apk';
        await adb(['install', '-r', '-t', 'example/$apk']);
        if (optedIn) {
          await adb([
            'shell',
            'pm',
            'grant',
            'io.swipelab.ux_example',
            'android.permission.READ_MEDIA_IMAGES',
          ]);
        }
        addTearDown(
          () => adb([
            'shell',
            'rm',
            '-rf',
            '/sdcard/Pictures/ux_example',
            '/sdcard/Movies/ux_example',
          ]),
        );
        final drive = await Process.run('flutter', [
          'drive',
          '--driver=test_driver/integration_test.dart',
          '--target=$target',
          '--device-id=$device',
          '--use-application-binary=$apk',
        ], workingDirectory: 'example');
        expect(drive.exitCode, 0, reason: '${drive.stdout}${drive.stderr}');
      },
      skip: skip,
    );
  }
}
