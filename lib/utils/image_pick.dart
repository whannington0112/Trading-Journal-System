import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../data/media_service.dart';

class PickedImage {
  const PickedImage(this.bytes, this.contentType);
  final Uint8List bytes;
  final String contentType;
}

/// Returns null when cancelled. Throws [FormatException] with a
/// user-friendly message for unusable files.
Future<PickedImage?> pickImage() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1800,
    imageQuality: 85,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > MediaService.maxBytes) {
    throw const FormatException('That image is larger than 5 MB. Choose a smaller one.');
  }
  return PickedImage(bytes, MediaService.contentTypeFor(file.name));
}