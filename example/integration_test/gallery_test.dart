import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ux/gallery.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // The build's ux.enable_gallery_photos. The host grants READ_MEDIA_IMAGES
  // to a build that opts in.
  const photos = bool.fromEnvironment('ux.enable_gallery_photos');
  final android = Platform.isAndroid;

  /// Adds a photo and a video of the app's own, which MediaStore shows the
  /// app with or without a read grant.
  Future<void> addOwnMedia() async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final photo = File('${dir.path}/ux_gallery_photo.png');
    await photo.writeAsBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
      ),
    );
    final clip = await rootBundle.load(
      'integration_test/assets/h264_32x32.mp4',
    );
    final video = File('${dir.path}/ux_gallery_video.mp4');
    await video.writeAsBytes(clip.buffer.asUint8List());
    expect(
      await XGallery.saveToLibrary(video.path, kind: XAssetKind.video),
      XGallerySaveStatus.saved,
    );
    expect(
      await XGallery.saveToLibrary(photo.path, kind: XAssetKind.image),
      XGallerySaveStatus.saved,
    );
  }

  testWidgets('an app that opts in to photos alone is granted on '
      'READ_MEDIA_IMAGES, and its albums and assets list photos alone', (
    tester,
  ) async {
    await addOwnMedia();
    expect(await XGallery.permission(), XGalleryPermission.granted);
    final assets = await XGallery.assets(start: 0, end: 100);
    expect({for (final asset in assets) asset.kind}, {XAssetKind.image});
    final albums = await XGallery.albums();
    expect({for (final album in albums) album.coverKind}, {XAssetKind.image});
  }, skip: !android || !photos);

  testWidgets('an app that opts in to no media kind answers unavailable '
      'without asking, and lists nothing', (tester) async {
    await addOwnMedia();
    expect(await XGallery.permission(), XGalleryPermission.unavailable);
    expect(await XGallery.requestPermission(), XGalleryPermission.unavailable);
    expect(await XGallery.albums(), isEmpty);
    expect(await XGallery.assets(start: 0, end: 100), isEmpty);
  }, skip: !android || photos);
}
