import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class MediaService {
  MediaService._();

  static final instance = MediaService._();
  static const maxBytes = 5 * 1024 * 1024;
  static const _bucket = 'journal-media';

  SupabaseStorageClient get _storage => Supabase.instance.client.storage;

  static String contentTypeFor(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return switch (extension) {
      'png' => 'image/png',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }

  Future<String> upload({
    required Uint8List bytes,
    required String folder,
    required String name,
    required String contentType,
  }) async {
    if (bytes.length > maxBytes) {
      throw const FormatException('That image is larger than 5 MB.');
    }
    final path = '$folder/$name';
    await _storage
        .from(_bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return path;
  }

  Future<Uint8List> load(String path) => _storage.from(_bucket).download(path);

  Future<void> remove(String path) async {
    await _storage.from(_bucket).remove([path]);
  }
}
