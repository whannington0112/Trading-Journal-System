import '../utils/formatters.dart';

enum AssetClass { forex, metals, energies, indices, yields }

extension AssetClassInfo on AssetClass {
  String get label => switch (this) {
    AssetClass.forex => 'Forex',
    AssetClass.metals => 'Metals',
    AssetClass.energies => 'Energies',
    AssetClass.indices => 'Indices',
    AssetClass.yields => 'Treasury yields',
  };
}

/// Everything needed to value a "pip" correctly. [aliases] are the other
/// names brokers use for the same instrument (already normalised).
class Instrument {
  const Instrument({
    required this.symbol,
    required this.name,
    required this.assetClass,
    required this.base,
    required this.quote,
    required this.pipSize,
    required this.contractSize,
    this.unit = '',
    this.minLot = 0.01,
    this.lotStep = 0.01,
    this.aliases = const [],
    this.custom = false,
  });

  final String symbol;
  final String name;
  final AssetClass assetClass;
  final String base;
  final String quote;
  final double pipSize;
  final double contractSize; // units per 1.00 lot
  final String unit;
  final double minLot;
  final double lotStep;
  final List<String> aliases;
  final bool custom;

  /// Metals, energies, indices and yields are specified differently by each
  /// broker, so the app asks the trader to double-check them.
  bool get verifySpec => assetClass != AssetClass.forex;

  String get contractLabel => switch (assetClass) {
    AssetClass.forex => '${formatAmount(contractSize, decimals: 0)} $base',
    AssetClass.indices =>
      '${formatNumber(contractSize, maxDecimals: 2)} $quote per index point',
    AssetClass.yields =>
      '${formatAmount(contractSize, decimals: 0)} $quote per 1.00 yield point',
    _ => '${formatAmount(contractSize, decimals: 0)} $unit',
  };

  String get pipDescription => switch (assetClass) {
    AssetClass.indices => '1 pip = ${formatNumber(pipSize)} index point',
    AssetClass.yields =>
      '1 pip = ${formatNumber(pipSize)} yield point (1 basis point)',
    _ => '1 pip = ${formatNumber(pipSize)}',
  };

  /// Money value of one pip for 1.00 lot, in [accountCurrency].
  /// - quote currency = account currency: exact.
  /// - base currency = account currency (forex): derived from [price].
  /// - otherwise needs [quoteToAccountRate] (value of 1 quote unit in the
  ///   account currency). Returns null when it can't be worked out.
  double? pipValue({
    required String accountCurrency,
    required double price,
    double? quoteToAccountRate,
  }) {
    final inQuote = contractSize * pipSize;
    if (quote == accountCurrency) return inQuote;
    if (base == accountCurrency) return price > 0 ? inQuote / price : null;
    if (quoteToAccountRate != null && quoteToAccountRate > 0) {
      return inQuote * quoteToAccountRate;
    }
    return null;
  }

  // ---------------- catalog ----------------
  static const _ccyNames = {
    'EUR': 'Euro',
    'USD': 'US Dollar',
    'GBP': 'British Pound',
    'JPY': 'Japanese Yen',
    'CHF': 'Swiss Franc',
    'CAD': 'Canadian Dollar',
    'AUD': 'Australian Dollar',
    'NZD': 'New Zealand Dollar',
    'ZAR': 'South African Rand',
    'MXN': 'Mexican Peso',
    'SGD': 'Singapore Dollar',
    'NOK': 'Norwegian Krone',
    'SEK': 'Swedish Krona',
  };

  static const _pairs = <(String, String)>[
    ('EUR', 'USD'),
    ('GBP', 'USD'),
    ('USD', 'JPY'),
    ('USD', 'CHF'),
    ('USD', 'CAD'),
    ('AUD', 'USD'),
    ('NZD', 'USD'),
    ('EUR', 'GBP'),
    ('EUR', 'JPY'),
    ('EUR', 'CHF'),
    ('EUR', 'AUD'),
    ('EUR', 'CAD'),
    ('EUR', 'NZD'),
    ('GBP', 'JPY'),
    ('GBP', 'CHF'),
    ('GBP', 'AUD'),
    ('GBP', 'CAD'),
    ('GBP', 'NZD'),
    ('AUD', 'JPY'),
    ('AUD', 'CAD'),
    ('AUD', 'CHF'),
    ('AUD', 'NZD'),
    ('CAD', 'JPY'),
    ('CAD', 'CHF'),
    ('CHF', 'JPY'),
    ('NZD', 'JPY'),
    ('NZD', 'CAD'),
    ('NZD', 'CHF'),
    ('USD', 'ZAR'),
    ('USD', 'MXN'),
    ('USD', 'SGD'),
    ('USD', 'NOK'),
    ('USD', 'SEK'),
  ];

  static Instrument _fx(String base, String quote) => Instrument(
    symbol: '$base$quote',
    name: '${_ccyNames[base] ?? base} / ${_ccyNames[quote] ?? quote}',
    assetClass: AssetClass.forex,
    base: base,
    quote: quote,
    pipSize: quote == 'JPY' ? 0.01 : 0.0001,
    contractSize: 100000,
    unit: base,
  );

  static final List<Instrument> defaults = [
    for (final p in _pairs) _fx(p.$1, p.$2),
    // ----- metals -----
    const Instrument(
      symbol: 'XAUUSD',
      name: 'Gold',
      assetClass: AssetClass.metals,
      base: 'XAU',
      quote: 'USD',
      pipSize: 0.1,
      contractSize: 100,
      unit: 'oz',
      aliases: ['GOLD'],
    ),
    const Instrument(
      symbol: 'XAGUSD',
      name: 'Silver',
      assetClass: AssetClass.metals,
      base: 'XAG',
      quote: 'USD',
      pipSize: 0.01,
      contractSize: 5000,
      unit: 'oz',
      aliases: ['SILVER'],
    ),
    const Instrument(
      symbol: 'XPTUSD',
      name: 'Platinum',
      assetClass: AssetClass.metals,
      base: 'XPT',
      quote: 'USD',
      pipSize: 0.1,
      contractSize: 50,
      unit: 'oz',
      aliases: ['PLATINUM'],
    ),
    const Instrument(
      symbol: 'XPDUSD',
      name: 'Palladium',
      assetClass: AssetClass.metals,
      base: 'XPD',
      quote: 'USD',
      pipSize: 0.1,
      contractSize: 100,
      unit: 'oz',
      aliases: ['PALLADIUM'],
    ),
    const Instrument(
      symbol: 'XCUUSD',
      name: 'Copper',
      assetClass: AssetClass.metals,
      base: 'XCU',
      quote: 'USD',
      pipSize: 0.001,
      contractSize: 25000,
      unit: 'lb',
      aliases: ['COPPER', 'HG', 'CUUSD'],
    ),
    // ----- energies -----
    const Instrument(
      symbol: 'USOIL',
      name: 'US Crude Oil (WTI)',
      assetClass: AssetClass.energies,
      base: 'USOIL',
      quote: 'USD',
      pipSize: 0.01,
      contractSize: 1000,
      unit: 'barrels',
      aliases: [
        'WTI',
        'XTIUSD',
        'CRUDE',
        'CRUDEOIL',
        'USCRUDE',
        'WTIUSD',
        'CL',
      ],
    ),
    const Instrument(
      symbol: 'UKOIL',
      name: 'Brent Crude Oil',
      assetClass: AssetClass.energies,
      base: 'UKOIL',
      quote: 'USD',
      pipSize: 0.01,
      contractSize: 1000,
      unit: 'barrels',
      aliases: ['BRENT', 'XBRUSD', 'BRENTOIL', 'UKBRENT'],
    ),
    const Instrument(
      symbol: 'XNGUSD',
      name: 'Natural Gas',
      assetClass: AssetClass.energies,
      base: 'XNG',
      quote: 'USD',
      pipSize: 0.001,
      contractSize: 10000,
      unit: 'mmBtu',
      aliases: ['NATGAS', 'NGAS', 'NG', 'NATURALGAS'],
    ),
    // ----- indices -----
    const Instrument(
      symbol: 'US30',
      name: 'Dow Jones 30',
      assetClass: AssetClass.indices,
      base: 'US30',
      quote: 'USD',
      pipSize: 1,
      contractSize: 1,
      aliases: ['DJI', 'DOW', 'DJ30', 'WS30', 'DOWJONES', 'YM'],
    ),
    const Instrument(
      symbol: 'US500',
      name: 'S&P 500',
      assetClass: AssetClass.indices,
      base: 'US500',
      quote: 'USD',
      pipSize: 1,
      contractSize: 1,
      aliases: ['SPX500', 'SPX', 'SP500', 'ES', 'SNP500'],
    ),
    const Instrument(
      symbol: 'US100',
      name: 'Nasdaq 100',
      assetClass: AssetClass.indices,
      base: 'US100',
      quote: 'USD',
      pipSize: 1,
      contractSize: 1,
      aliases: ['NAS100', 'USTEC', 'NDX', 'NQ', 'NASDAQ', 'NASDAQ100'],
    ),
    const Instrument(
      symbol: 'US2000',
      name: 'Russell 2000',
      assetClass: AssetClass.indices,
      base: 'US2000',
      quote: 'USD',
      pipSize: 1,
      contractSize: 1,
      aliases: ['RUSSELL', 'RTY', 'RUSSELL2000'],
    ),
    const Instrument(
      symbol: 'UK100',
      name: 'FTSE 100',
      assetClass: AssetClass.indices,
      base: 'UK100',
      quote: 'GBP',
      pipSize: 1,
      contractSize: 1,
      aliases: ['FTSE', 'FTSE100'],
    ),
    const Instrument(
      symbol: 'DE40',
      name: 'DAX 40 (Germany)',
      assetClass: AssetClass.indices,
      base: 'DE40',
      quote: 'EUR',
      pipSize: 1,
      contractSize: 1,
      aliases: ['GER40', 'DAX', 'DE30', 'DAX40', 'GER30'],
    ),
    const Instrument(
      symbol: 'JP225',
      name: 'Nikkei 225 (Japan)',
      assetClass: AssetClass.indices,
      base: 'JP225',
      quote: 'JPY',
      pipSize: 1,
      contractSize: 1,
      aliases: ['NIKKEI', 'JPN225', 'NI225', 'NIKKEI225'],
    ),
    // ----- treasury yields -----
    const Instrument(
      symbol: 'US02Y',
      name: 'US 2-Year Treasury Yield',
      assetClass: AssetClass.yields,
      base: 'US02Y',
      quote: 'USD',
      pipSize: 0.01,
      contractSize: 1000,
      aliases: ['UST2Y', 'US2Y'],
    ),
    const Instrument(
      symbol: 'US05Y',
      name: 'US 5-Year Treasury Yield',
      assetClass: AssetClass.yields,
      base: 'US05Y',
      quote: 'USD',
      pipSize: 0.01,
      contractSize: 1000,
      aliases: ['UST5Y', 'US5Y'],
    ),
    const Instrument(
      symbol: 'US10Y',
      name: 'US 10-Year Treasury Yield',
      assetClass: AssetClass.yields,
      base: 'US10Y',
      quote: 'USD',
      pipSize: 0.01,
      contractSize: 1000,
      aliases: ['UST10Y', 'TNX'],
    ),
    const Instrument(
      symbol: 'US30Y',
      name: 'US 30-Year Treasury Yield',
      assetClass: AssetClass.yields,
      base: 'US30Y',
      quote: 'USD',
      pipSize: 0.01,
      contractSize: 1000,
      aliases: ['UST30Y', 'US30YR'],
    ),
  ];

  static const popularSymbols = [
    'EURUSD',
    'GBPUSD',
    'USDJPY',
    'XAUUSD',
    'XAGUSD',
    'USOIL',
    'US30',
    'US100',
  ];

  static List<Instrument> get popular => [
    for (final s in popularSymbols) bySymbol(s)!,
  ];

  static String normalize(String s) =>
      s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static final Map<String, Instrument> _index = () {
    final m = <String, Instrument>{};
    for (final i in defaults) {
      m[i.symbol] = i;
    }
    for (final i in defaults) {
      for (final a in i.aliases) {
        m.putIfAbsent(a, () => i);
      }
    }
    return m;
  }();

  static List<Instrument> _custom = const [];

  /// Your own instruments and broker specs. One with the same symbol as a
  /// built-in replaces it everywhere.
  static void setCustom(List<Instrument> list) => _custom = list;

  static List<Instrument> get all => [
    ..._custom,
    for (final d in defaults)
      if (!_custom.any((c) => c.symbol == d.symbol)) d,
  ];

  static const _suffixes = ['CASH', 'PRO', 'ECN', 'RAW', 'M', 'C', 'I'];

  static Instrument? _find(String key) {
    for (final c in _custom) {
      if (c.symbol == key || c.aliases.contains(key)) return c;
    }
    final hit = _index[key];
    if (hit == null) return null;
    for (final c in _custom) {
      if (c.symbol == hit.symbol) return c; // GOLD resolves to your XAUUSD
    }
    return hit;
  }

  /// Finds an instrument by symbol, alias (GOLD, NAS100, WTI) or a symbol
  /// with a broker suffix. Returns null for unknown symbols.
  static Instrument? bySymbol(String s) {
    final key = normalize(s);
    if (key.isEmpty) return null;
    final hit = _find(key);
    if (hit != null) return hit;
    for (final suffix in _suffixes) {
      if (key.length > suffix.length && key.endsWith(suffix)) {
        final h = _find(key.substring(0, key.length - suffix.length));
        if (h != null) return h;
      }
    }
    return null;
  }

  /// Type-ahead search over symbol, alias, name and category.
  static List<Instrument> search(String q, {int limit = 40}) {
    final pool = all;
    final key = normalize(q);
    if (key.isEmpty) return pool;
    final scored = <(int, int, Instrument)>[];
    for (var i = 0; i < pool.length; i++) {
      final ins = pool[i];
      final names = normalize(ins.name);
      int? score;
      if (ins.symbol == key || ins.aliases.contains(key)) {
        score = 0;
      } else if (ins.symbol.startsWith(key)) {
        score = 1;
      } else if (ins.aliases.any((a) => a.startsWith(key))) {
        score = 2;
      } else if (ins.symbol.contains(key) ||
          names.contains(key) ||
          normalize(ins.assetClass.label).contains(key) ||
          ins.aliases.any((a) => a.contains(key))) {
        score = 3;
      }
      if (score != null) scored.add((score, i, ins));
    }
    scored.sort(
      (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
    );
    return [for (final s in scored.take(limit)) s.$3];
  }
}
