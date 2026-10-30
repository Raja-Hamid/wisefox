import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:wisefox/features/profile/data/datasources/avatar_image_source.dart';

class MockImagePicker extends Mock implements ImagePicker {}

void main() {
  setUpAll(() => registerFallbackValue(ImageSource.gallery));

  String? sniff(List<int> bytes) =>
      ImagePickerAvatarSource.imageContentType(Uint8List.fromList(bytes));

  test('recognises JPEG, PNG and WebP by their leading bytes', () {
    expect(sniff([0xFF, 0xD8, 0xFF, 0xE0, 0, 0]), 'image/jpeg');
    expect(
      sniff([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0]),
      'image/png',
    );
    expect(
      sniff([
        ...'RIFF'.codeUnits,
        1, 2, 3, 4, //
        ...'WEBP'.codeUnits,
        ...'VP8 '.codeUnits,
      ]),
      'image/webp',
    );
  });

  test('anything else, or too short, is unknown', () {
    expect(sniff([]), isNull);
    expect(sniff([0xFF, 0xD8]), isNull);
    expect(sniff('GIF89a'.codeUnits), isNull);
    expect(
      sniff([...'RIFF'.codeUnits, 1, 2, 3, 4, ...'WAVE'.codeUnits]),
      isNull,
    );
  });

  group('pick', () {
    late MockImagePicker picker;
    late ImagePickerAvatarSource source;
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2]);

    void stubPick(XFile? result) {
      when(
        () => picker.pickImage(
          source: any(named: 'source'),
          maxWidth: any(named: 'maxWidth'),
          maxHeight: any(named: 'maxHeight'),
          imageQuality: any(named: 'imageQuality'),
          preferredCameraDevice: any(named: 'preferredCameraDevice'),
          requestFullMetadata: any(named: 'requestFullMetadata'),
        ),
      ).thenAnswer((_) async => result);
    }

    setUp(() {
      registerFallbackValue(CameraDevice.rear);
      picker = MockImagePicker();
      source = ImagePickerAvatarSource(picker: picker);
    });

    for (final (kind, expected) in [
      (AvatarSourceKind.camera, ImageSource.camera),
      (AvatarSourceKind.gallery, ImageSource.gallery),
    ]) {
      test(
        '${kind.name} opens $expected, capped at 512 x 512 px and 80%',
        () async {
          stubPick(XFile.fromData(jpeg));
          await source.pick(kind);
          verify(
            () => picker.pickImage(
              source: expected,
              maxWidth: 512,
              maxHeight: 512,
              imageQuality: 80,
              preferredCameraDevice: CameraDevice.front,
            ),
          ).called(1);
        },
      );
    }

    test('returns the bytes with the content type sniffed from them', () async {
      // The platform's mime type is wrong on purpose: the bytes win.
      stubPick(XFile.fromData(jpeg, mimeType: 'image/png'));
      final picked = await source.pick(AvatarSourceKind.gallery);
      expect(picked!.bytes, jpeg);
      expect(picked.contentType, 'image/jpeg');
    });

    test('falls back to the reported type, then octet-stream', () async {
      final gif = Uint8List.fromList('GIF89a'.codeUnits);
      stubPick(XFile.fromData(gif, mimeType: 'image/gif'));
      expect(
        (await source.pick(AvatarSourceKind.gallery))!.contentType,
        'image/gif',
      );
      stubPick(XFile.fromData(gif));
      expect(
        (await source.pick(AvatarSourceKind.gallery))!.contentType,
        'application/octet-stream',
      );
    });

    test('a cancelled pick is null', () async {
      stubPick(null);
      expect(await source.pick(AvatarSourceKind.camera), isNull);
    });
  });

  group('retrieveLost', () {
    late MockImagePicker picker;
    final png = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, //
    ]);

    setUp(() => picker = MockImagePicker());

    void stubLost(LostDataResponse response) =>
        when(() => picker.retrieveLostData()).thenAnswer((_) async => response);

    test('returns the photo Android kept after destroying the app', () async {
      stubLost(LostDataResponse(file: XFile.fromData(png)));
      final source = ImagePickerAvatarSource(
        picker: picker,
        canLosePicks: true,
      );
      final lost = await source.retrieveLost();
      expect(lost!.bytes, png);
      expect(lost.contentType, 'image/png');
    });

    test('nothing lost, or only a lost error, is null', () async {
      final source = ImagePickerAvatarSource(
        picker: picker,
        canLosePicks: true,
      );
      stubLost(LostDataResponse.empty());
      expect(await source.retrieveLost(), isNull);
      stubLost(
        LostDataResponse(
          exception: PlatformException(code: 'camera_access_denied'),
          type: RetrieveType.image,
        ),
      );
      expect(await source.retrieveLost(), isNull);
    });

    test('is never asked off Android', () async {
      final source = ImagePickerAvatarSource(
        picker: picker,
        canLosePicks: false,
      );
      expect(await source.retrieveLost(), isNull);
      verifyNever(() => picker.retrieveLostData());
    });

    test('defaults to Android only', () async {
      stubLost(LostDataResponse(file: XFile.fromData(png)));
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(
        await ImagePickerAvatarSource(picker: picker).retrieveLost(),
        isNull,
      );
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(
        await ImagePickerAvatarSource(picker: picker).retrieveLost(),
        isNotNull,
      );
    });
  });
}
