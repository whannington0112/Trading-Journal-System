import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

class PickedText {
  const PickedText(this.name, this.text);
  final String name;
  final String text;
}

/// UTF-8, or the UTF-16 that Excel's "Unicode text" export produces.
String decodeText(Uint8List b) {
  if (b.length >= 2 && b[0] == 0xFF && b[1] == 0xFE) {
    final codes = <int>[
      for (var i = 2; i + 1 < b.length; i += 2) b[i] | (b[i + 1] << 8),
    ];
    return String.fromCharCodes(codes);
  }
  return utf8.decode(b, allowMalformed: true);
}

Future<PickedText?> pickCsvFile() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['csv', 'txt'],
  );
  if (files.isEmpty) return null;
  final f = files.first;
  return PickedText(f.name, decodeText(await f.readAsBytes()));
}

/// Returns false when the user cancelled.
Future<bool> saveTextFile({required String fileName, required String text}) async {
  // A UTF-8 byte-order mark makes Excel read the file correctly.
  final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(text)]);
  final saved = await FilePicker.saveFile(
    dialogTitle: 'Save your journal',
    fileName: fileName,
    bytes: bytes,
  );
  return saved != null;
}