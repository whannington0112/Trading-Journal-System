String _detectDelimiter(String text) {
  final end = text.indexOf('\n');
  final first = end < 0 ? text : text.substring(0, end);
  var best = ',';
  var bestCount = 0;
  for (final d in [',', ';', '\t']) {
    final n = d.allMatches(first).length;
    if (n > bestCount) {
      best = d;
      bestCount = n;
    }
  }
  return best;
}

/// Reads CSV text: quoted cells, doubled quotes, newlines inside quotes,
/// a leading BOM, and comma, semicolon or tab delimiters.
List<List<String>> parseCsv(String input, {String? delimiter}) {
  final text = input.startsWith('\uFEFF') ? input.substring(1) : input;
  final d = delimiter ?? _detectDelimiter(text);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      inQuotes = true;
    } else if (c == d) {
      row.add(cell.toString());
      cell.clear();
    } else if (c == '\n' || c == '\r') {
      if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(c);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows.where((r) => r.any((c) => c.trim().isNotEmpty)).toList();
}

String toCsv(List<List<String>> rows, {String delimiter = ','}) {
  String esc(String s) =>
      (s.contains(delimiter) || s.contains('"') || s.contains('\n') || s.contains('\r'))
          ? '"${s.replaceAll('"', '""')}"'
          : s;
  return rows.map((r) => r.map(esc).join(delimiter)).join('\r\n');
}