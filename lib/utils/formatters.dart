String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

String formatDateTime(DateTime d) =>
    '${formatDate(d)} ${_two(d.hour)}:${_two(d.minute)}';

/// 0.00010 -> "0.0001", 10.0 -> "10", 6.5 -> "6.5"
String formatNumber(double v, {int maxDecimals = 5}) {
  var s = v.toStringAsFixed(maxDecimals);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
  }
  return s;
}

/// 12,345.67 (adds a minus sign for negatives, never for "-0.00").
String formatAmount(double value, {int decimals = 2}) {
  final fixed = value.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final isZero = double.parse(fixed) == 0;
  final sign = (value < 0 && !isZero) ? '-' : '';
  return decimals > 0 ? '$sign$intPart.${parts[1]}' : '$sign$intPart';
}

const _symbols = <String, String>{
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'JPY': '¥',
  'AUD': r'A$',
  'CAD': r'C$',
  'NGN': '₦',
  'ZAR': 'R ',
  'KES': 'KSh ',
  'UGX': 'USh ',
  'CHF': 'CHF ',
};

String currencySymbol(String code) => _symbols[code] ?? '$code ';

int currencyDecimals(String code) => (code == 'JPY' || code == 'UGX') ? 0 : 2;

/// $1,234.50 or -$1,234.50
String formatCurrency(double value, [String currency = 'USD']) {
  final body = formatAmount(value, decimals: currencyDecimals(currency));
  return body.startsWith('-')
      ? '-${currencySymbol(currency)}${body.substring(1)}'
      : '${currencySymbol(currency)}$body';
}

/// Always signed: +$40.00, -$17.50 (zero has no sign).
String formatMoney(double value, [String currency = 'USD']) {
  final d = currencyDecimals(currency);
  final body = formatAmount(value.abs(), decimals: d);
  final isZero = double.parse(value.abs().toStringAsFixed(d)) == 0;
  final sign = isZero ? '' : (value < 0 ? '-' : '+');
  return '$sign${currencySymbol(currency)}$body';
}

/// Parses what a trader types.
///
/// Prices, lots and pips: a single comma is a decimal comma ("1,0850").
/// Money fields ([amount] = true): "10,000" is ten thousand, while "10,5"
/// is ten and a half. Returns null for anything that isn't a finite number.
double? parseNumber(String? v, {bool amount = false}) {
  var s = (v ?? '').replaceAll(RegExp(r'[\s\u00A0]'), '');
  if (s.isEmpty) return null;

  if (s.contains(',') && s.contains('.')) {
    // Whichever separator comes last is the decimal one.
    s = s.lastIndexOf(',') > s.lastIndexOf('.')
        ? s.replaceAll('.', '').replaceAll(',', '.')
        : s.replaceAll(',', '');
  } else if (s.contains(',')) {
    final parts = s.split(',');
    final multiple = parts.length > 2;
    final thousandsLike = parts.last.length == 3 && parts.first.isNotEmpty;
    s = (multiple || (amount && thousandsLike))
        ? s.replaceAll(',', '')
        : s.replaceAll(',', '.');
  }
  final n = double.tryParse(s);
  return (n == null || !n.isFinite) ? null : n;
}

const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Fri 18 Dec 2026
String formatDayLabel(DateTime d) =>
    '${weekdayNames[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1].substring(0, 3)} ${d.year}';

String formatPercent(double v, {int decimals = 2, bool signed = false}) {
  final body = v.abs().toStringAsFixed(decimals);
  final isZero = double.parse(body) == 0;
  final sign = isZero ? '' : (v < 0 ? '-' : (signed ? '+' : ''));
  return '$sign$body%';
}

/// +1.2k, -350, +2.5M (for tight spaces such as calendar cells).
String formatCompact(double v) {
  final a = v.abs();
  final sign = v < 0 ? '-' : (v > 0 ? '+' : '');
  if (a >= 1e6) return '$sign${(a / 1e6).toStringAsFixed(1)}M';
  if (a >= 1e3) return '$sign${(a / 1e3).toStringAsFixed(1)}k';
  return '$sign${a.toStringAsFixed(a >= 100 ? 0 : 1)}';
}

String formatDuration(double minutes) {
  if (minutes < 60) return '${minutes.round()}m';
  final h = minutes / 60;
  if (h < 48) return '${h.toStringAsFixed(1)}h';
  return '${(h / 24).toStringAsFixed(1)}d';
}

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  if (d.inDays < 30) return '${d.inDays}d ago';
  return formatDate(t);
}