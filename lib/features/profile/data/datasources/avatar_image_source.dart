import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:image_picker/image_picker.dart';

/// Where a new profile photo comes from.
enum AvatarSourceKind { camera, gallery }

/// An image picked for the avatar, ready to upload.
class PickedAvatar {
  final Uint8List bytes;

  /// `image/jpeg`, `image/png` or `image/webp` when recognised; otherwise
  /// whatever the platform reported (the upload then refuses it).
  final String contentType;

  const PickedAvatar({required this.bytes, required this.contentType});
}

/// Picks a profile photo. Registered in DI so widget and device tests can
/// substitute a fake that returns fixed bytes.
abstract interface class AvatarImageSource {
  /// Resolves to null when the user cancels. Throws (usually a
  /// `PlatformException`) when the camera or library cannot be opened.
  Future<PickedAvatar?> pick(AvatarSourceKind kind);

  /// A photo picked after Android destroyed the app while the camera or
  /// library was open, which [pick] never returned. Null when there is
  /// none (always on iOS). Reading it clears it.
  Future<PickedAvatar?> retrieveLost();
}

/// [AvatarImageSource] backed by `image_picker`: scaled to fit in
/// [maxWidth] x [maxHeight] px (the avatar is a square crop, so a tall
/// screenshot gains nothing from its full height) and re-encoded at
/// [imageQuality]% (JPEG; the picker keeps PNGs lossless).
class ImagePickerAvatarSource implements AvatarImageSource {
  static const maxWidth = 512.0;
  static const maxHeight = 512.0;
  static const imageQuality = 80;

  final ImagePicker _picker;

  /// Only Android can lose a pick (`retrieveLostData` throws elsewhere).
  final bool _canLosePicks;

  ImagePickerAvatarSource({ImagePicker? picker, bool? canLosePicks})
    : _picker = picker ?? ImagePicker(),
      _canLosePicks =
          canLosePicks ?? defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<PickedAvatar?> pick(AvatarSourceKind kind) async {
    final file = await _picker.pickImage(
      source: switch (kind) {
        AvatarSourceKind.camera => ImageSource.camera,
        AvatarSourceKind.gallery => ImageSource.gallery,
      },
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
      preferredCameraDevice: CameraDevice.front,
    );
    if (file == null) return null;
    return _read(file);
  }

  @override
  Future<PickedAvatar?> retrieveLost() async {
    if (!_canLosePicks) return null;
    final response = await _picker.retrieveLostData();
    // A pick that failed before the app was destroyed (`response.exception`)
    // is dropped: the user has long since left that screen.
    final file = response.isEmpty ? null : response.file;
    if (file == null) return null;
    return _read(file);
  }

  Future<PickedAvatar> _read(XFile file) async {
    final bytes = await file.readAsBytes();
    return PickedAvatar(
      bytes: bytes,
      contentType:
          imageContentType(bytes) ??
          file.mimeType ??
          'application/octet-stream',
    );
  }

  /// Recognises JPEG, PNG and WebP by their leading bytes. `XFile.mimeType`
  /// is usually null on Android and iOS, and the picker may re-encode the
  /// file, so the bytes are the reliable source.
  static String? imageContentType(Uint8List bytes) {
    bool startsWith(List<int> magic, [int offset = 0]) {
      if (bytes.length < offset + magic.length) return false;
      for (var i = 0; i < magic.length; i++) {
        if (bytes[offset + i] != magic[i]) return false;
      }
      return true;
    }

    if (startsWith(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return 'image/png';
    }
    if (startsWith(const [0x52, 0x49, 0x46, 0x46]) && // RIFF
        startsWith(const [0x57, 0x45, 0x42, 0x50], 8)) {
      // WEBP
      return 'image/webp';
    }
    return null;
  }
}
