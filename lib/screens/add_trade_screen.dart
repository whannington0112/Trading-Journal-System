import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../data/media_service.dart';
import '../data/workspace.dart';
import '../models/instrument.dart';
import '../models/playbook_item.dart';
import '../models/trade.dart';
import '../utils/formatters.dart';
import '../utils/guardrails.dart';
import '../utils/image_pick.dart';
import '../utils/pickers.dart';
import '../utils/risk_engine.dart';
import '../widgets/app_card.dart';
import '../widgets/guardrail_banner.dart';
import '../widgets/instrument_picker.dart';
import '../widgets/media_widgets.dart';
import '../widgets/result_card.dart';

class AddTradeScreen extends StatefulWidget {
  const AddTradeScreen({
    super.key,
    this.existing,
    this.currency = 'USD',
    this.balance,
    this.strategies = const [],
  });

  /// When set, the form edits this trade instead of creating a new one.
  final Trade? existing;
  final String currency;
  final double? balance;
  final List<String> strategies;

  @override
  State<AddTradeScreen> createState() => _AddTradeScreenState();
}

class _Preview {
  const _Preview({
    this.riskPips,
    this.riskAmount,
    this.riskPct,
    this.plannedRR,
    this.resultPips,
    this.estNet,
    this.rMultiple,
  });

  final double? riskPips;
  final double? riskAmount;
  final double? riskPct;
  final double? plannedRR;
  final double? resultPips;
  final double? estNet;
  final double? rMultiple;
}

class _AddTradeScreenState extends State<AddTradeScreen> {
  final _formKey = GlobalKey<FormState>();
  late final String _tradeId;

  late final TextEditingController _symbol;
  late final TextEditingController _entry;
  late final TextEditingController _sl;
  late final TextEditingController _tp;
  late final TextEditingController _lots;
  late final TextEditingController _riskPct;
  late final TextEditingController _commission;
  late final TextEditingController _exit;
  late final TextEditingController _swap;
  late final TextEditingController _profit;
  late final TextEditingController _pipSizeO;
  late final TextEditingController _pipValueO;
  late final TextEditingController _rate;
  late final TextEditingController _strategy;
  late final TextEditingController _tags;
  late final TextEditingController _notes;

  late TradeDirection _direction;
  late bool _closed;
  late DateTime _opened;
  late DateTime _closedAt;
  Emotion? _emotion;
  late bool _followedPlan;
  late int _rating;
  late final Set<String> _mistakes;
  late final Map<String, bool> _ruleChecks;
  bool _brokeLimits = false;

  String? _lastResolved;
  bool _saving = false;

  // screenshots
  String? _entryPath;
  String? _exitPath;
  Uint8List? _entryBytes;
  Uint8List? _exitBytes;
  String? _entryType;
  String? _exitType;
  final List<String> _toDelete = [];

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    _tradeId = t?.id ?? const Uuid().v4();
    String n(double? v) => v == null ? '' : formatNumber(v);
    String nz(double? v) => (v == null || v == 0) ? '' : formatNumber(v);

    _symbol = TextEditingController(text: t?.symbol ?? '');
    _entry = TextEditingController(text: n(t?.entryPrice));
    _sl = TextEditingController(text: n(t?.stopLoss));
    _tp = TextEditingController(text: n(t?.takeProfit));
    _lots = TextEditingController(text: n(t?.lotSize));
    _riskPct = TextEditingController(text: '1');
    _commission = TextEditingController(text: nz(t?.commission));
    _exit = TextEditingController(text: n(t?.exitPrice));
    _swap = TextEditingController(text: nz(t?.swap));
    _profit = TextEditingController(text: n(t?.profit));
    _pipSizeO = TextEditingController(text: n(t?.pipSize));
    _pipValueO = TextEditingController(text: n(t?.pipValue));
    _rate = TextEditingController();
    _strategy = TextEditingController(text: t?.strategy ?? '');
    _tags = TextEditingController(text: (t?.tags ?? const []).join(', '));
    _notes = TextEditingController(text: t?.notes ?? '');

    _direction = t?.direction ?? TradeDirection.buy;
    _closed = t?.isClosed ?? false; // new trades start as open
    _opened = t?.openedAt ?? DateTime.now();
    _closedAt = t?.closedAt ?? DateTime.now();
    _emotion = t?.emotion;
    _followedPlan = t?.followedPlan ?? true;
    _rating = t?.rating ?? 0;
    _mistakes = {...?t?.mistakes};
    _ruleChecks = {...?t?.ruleChecks};
    _entryPath = t?.entryImage;
    _exitPath = t?.exitImage;

    _lastResolved = Instrument.bySymbol(_symbol.text)?.symbol;
    for (final c in [
      _symbol,
      _entry,
      _sl,
      _tp,
      _lots,
      _commission,
      _exit,
      _swap,
      _profit,
      _pipSizeO,
      _pipValueO,
      _rate,
    ]) {
      c.addListener(_refresh);
    }
    _symbol.addListener(_symbolChanged);
  }

  List<PlaybookItem> _rulesForForm() {
    final pb = Workspace.current?.playbook;
    if (pb == null) return const [];
    final active = pb.rules;
    final retired = <PlaybookItem>[
      for (final id in _ruleChecks.keys)
        if (!active.any((r) => r.id == id)) ?pb.byId(id),
    ];
    return [...active, ...retired];
  }

  List<String> get _mistakeOptions {
    final pb = Workspace.current?.playbook;
    final base = (pb == null || pb.mistakes.isEmpty)
        ? tradeMistakes
        : [for (final m in pb.mistakes) m.label];
    return [
      ...base,
      for (final m in _mistakes)
        if (!base.contains(m)) m,
    ];
  }

  bool get _planFollowed {
    final rules = _rulesForForm();
    if (rules.isEmpty) return _followedPlan;
    return rules.every((r) => _ruleChecks[r.id] == true);
  }

  Map<String, bool> _ruleChecksToSave() {
    final rules = _rulesForForm();
    if (rules.isEmpty) return widget.existing?.ruleChecks ?? const {};
    return {for (final r in rules) r.id: _ruleChecks[r.id] ?? false};
  }

  List<Widget> _planWidgets(BuildContext context) {
    final rules = _rulesForForm();
    if (rules.isEmpty) {
      return [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('I followed my trading plan'),
          subtitle: const Text('Add your own rules under Account > Playbook'),
          value: _followedPlan,
          onChanged: (v) => setState(() => _followedPlan = v),
        ),
      ];
    }
    final done = rules.where((r) => _ruleChecks[r.id] == true).length;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'Pre-trade rules',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
          Text(
            '$done of ${rules.length}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      for (final r in rules)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(r.archived ? '${r.label} (retired)' : r.label),
          value: _ruleChecks[r.id] ?? false,
          onChanged: (v) => setState(() => _ruleChecks[r.id] = v ?? false),
        ),
      const SizedBox(height: 8),
    ];
  }

  @override
  void dispose() {
    for (final c in [
      _symbol,
      _entry,
      _sl,
      _tp,
      _lots,
      _riskPct,
      _commission,
      _exit,
      _swap,
      _profit,
      _pipSizeO,
      _pipValueO,
      _rate,
      _strategy,
      _tags,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  /// A different instrument means old manual overrides no longer apply.
  void _symbolChanged() {
    final s = Instrument.bySymbol(_symbol.text)?.symbol;
    if (s != _lastResolved) {
      _lastResolved = s;
      if (s != null) {
        _pipSizeO.clear();
        _pipValueO.clear();
      }
    }
  }

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------- derived values ----------
  Instrument? get _inst => Instrument.bySymbol(_symbol.text);

  double? get _pipSize {
    final manual = parseNumber(_pipSizeO.text);
    if (manual != null && manual > 0) return manual;
    return _inst?.pipSize;
  }

  double? get _pipValue {
    final manual = parseNumber(_pipValueO.text, amount: true);
    if (manual != null && manual > 0) return manual;
    final i = _inst;
    final price = parseNumber(_entry.text);
    if (i == null || price == null || price <= 0) return null;
    return i.pipValue(
      accountCurrency: widget.currency,
      price: price,
      quoteToAccountRate: parseNumber(_rate.text),
    );
  }

  bool get _needsRate {
    final i = _inst;
    final price = parseNumber(_entry.text);
    if (i == null || price == null || price <= 0) return false;
    final manual = parseNumber(_pipValueO.text, amount: true) ?? 0;
    return manual <= 0 &&
        i.quote != widget.currency &&
        i.base != widget.currency;
  }

  double? get _balanceBefore {
    final b = widget.balance;
    if (b == null) return null;
    return b - (widget.existing?.profit ?? 0);
  }

  _Preview _preview() {
    final pip = _pipSize;
    final pv = _pipValue;
    final lots = parseNumber(_lots.text);
    final e = parseNumber(_entry.text);
    final sl = parseNumber(_sl.text);
    final tp = parseNumber(_tp.text);
    final ex = parseNumber(_exit.text);
    final actual = parseNumber(_profit.text, amount: true);
    final comm = parseNumber(_commission.text, amount: true) ?? 0;
    final swap = parseNumber(_swap.text, amount: true) ?? 0;
    if (pip == null || pip <= 0 || e == null) return const _Preview();

    final riskPips = sl == null ? null : (e - sl).abs() / pip;
    final riskAmount = (riskPips == null || pv == null || lots == null)
        ? null
        : riskPips * pv * lots + comm;
    final bal = _balanceBefore;
    final riskPct = (riskAmount != null && bal != null && bal > 0)
        ? riskAmount / bal * 100
        : null;

    double? rr;
    if (sl != null && tp != null && e != sl) {
      rr = (tp - e).abs() / (e - sl).abs();
    }

    double? resultPips;
    if (_closed && ex != null) {
      final diff = _direction == TradeDirection.buy ? ex - e : e - ex;
      resultPips = diff / pip;
    }
    final gross = (resultPips == null || pv == null || lots == null)
        ? null
        : resultPips * pv * lots;
    final net = gross == null ? null : gross - comm + swap;
    final pnl = actual ?? net;
    final r = (riskAmount != null && riskAmount > 0 && pnl != null)
        ? pnl / riskAmount
        : null;

    return _Preview(
      riskPips: riskPips,
      riskAmount: riskAmount,
      riskPct: riskPct,
      plannedRR: rr,
      resultPips: resultPips,
      estNet: net,
      rMultiple: r,
    );
  }

  // ---------- validation ----------
  bool _blank(String? v) => v == null || v.trim().isEmpty;

  String? _vSymbol(String? v) {
    final s = (v ?? '').trim();
    if (s.length < 2) return 'Type a symbol, or pick one from the list';
    if (Instrument.bySymbol(s) == null) {
      if ((parseNumber(_pipSizeO.text) ?? 0) <= 0 ||
          (parseNumber(_pipValueO.text, amount: true) ?? 0) <= 0) {
        return 'Unknown symbol: set pip size and pip value under Advanced';
      }
    }
    return null;
  }

  String? _vPositive(String? v) {
    final n = parseNumber(v);
    return (n == null || n <= 0) ? 'Enter a number above 0' : null;
  }

  String? _vPrice(String? v) {
    final n = parseNumber(v);
    return (n == null || n <= 0) ? 'Enter a price' : null;
  }

  String? _vStop(String? v) {
    if (_blank(v)) return null;
    final sl = parseNumber(v);
    if (sl == null || sl <= 0) return 'Enter a valid price';
    final e = parseNumber(_entry.text);
    if (e == null) return null;
    if (_direction == TradeDirection.buy && sl >= e) {
      return 'For a buy, stop loss must be below entry';
    }
    if (_direction == TradeDirection.sell && sl <= e) {
      return 'For a sell, stop loss must be above entry';
    }
    return null;
  }

  String? _vTarget(String? v) {
    if (_blank(v)) return null;
    final tp = parseNumber(v);
    if (tp == null || tp <= 0) return 'Enter a valid price';
    final e = parseNumber(_entry.text);
    if (e == null) return null;
    if (_direction == TradeDirection.buy && tp <= e) {
      return 'For a buy, take profit must be above entry';
    }
    if (_direction == TradeDirection.sell && tp >= e) {
      return 'For a sell, take profit must be below entry';
    }
    return null;
  }

  String? _vCost(String? v) {
    if (_blank(v)) return null;
    final n = parseNumber(v, amount: true);
    return (n == null || n < 0) ? 'Enter 0 or more' : null;
  }

  String? _vAny(String? v) {
    if (_blank(v)) return null;
    return parseNumber(v, amount: true) == null ? 'Enter a number' : null;
  }

  String? _vProfit(String? v) => parseNumber(v, amount: true) == null
      ? 'Enter the net P/L, or tap Use estimate'
      : null;

  String? _vRate(String? v) {
    final n = parseNumber(v);
    return (n == null || n <= 0) ? 'Enter the conversion rate' : null;
  }

  // ---------- actions ----------
  void _pickInstrument(Instrument i) {
    _pipSizeO.clear();
    _pipValueO.clear();
    _symbol.text = i.symbol;
  }

  /// Asks for confirmation when a new trade for today goes past a limit you set.
  Future<bool> _checkGuardrails(_Preview p) async {
    final w = Workspace.current;
    if (w == null || widget.existing != null) return true;
    final now = DateTime.now();
    final today =
        _opened.year == now.year &&
        _opened.month == now.month &&
        _opened.day == now.day;
    final limits = w.risk.limits;
    final reasons = <String>[];

    if (today) {
      final report = evaluateGuardrails(
        limits: limits,
        trades: w.trades.trades,
        flows: w.trades.flows,
        startingBalance: w.trades.startingBalance,
        now: now,
        currency: w.trades.currency,
      );
      for (final c in report.checks) {
        if (c.status == GuardStatus.breached) reasons.add(c.title);
      }
    }
    final limit = limits.maxRiskPct;
    if (limit != null && p.riskPct != null && p.riskPct! > limit) {
      reasons.add(
        'This trade risks ${p.riskPct!.toStringAsFixed(2)}%, above your '
        '${formatNumber(limit, maxDecimals: 2)}% per-trade limit',
      );
    }
    if (reasons.isEmpty) return true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('You are past a limit you set'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final r in reasons)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $r'),
              ),
            const SizedBox(height: 8),
            const Text(
              'Logging it is fine: the journal should show what really happened. '
              'It will be tagged "Broke my limits" so you can see what that costs.',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log it anyway'),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    _brokeLimits = true;
    return true;
  }

  void _sizeFromRisk() {
    final pct = parseNumber(_riskPct.text);
    final bal = _balanceBefore;
    final pv = _pipValue;
    final pip = _pipSize;
    final e = parseNumber(_entry.text);
    final sl = parseNumber(_sl.text);
    if (pct == null || pct <= 0) {
      return _say('Enter the percentage you want to risk.');
    }
    if (bal == null || bal <= 0) {
      return _say(
        'Your balance is zero. Add funds first under Account > Balance & funds.',
      );
    }
    if (e == null || sl == null) {
      return _say('Enter the entry price and stop loss first.');
    }
    if (pv == null || pip == null) {
      return _say('Pick an instrument so the pip value is known.');
    }

    final inst = _inst;
    final plan = planPosition(
      riskAmount: bal * pct / 100,
      stopPips: (e - sl).abs() / pip,
      pipValue: pv,
      lotStep: inst?.lotStep ?? 0.01,
      minLot: inst?.minLot ?? 0.01,
    );
    if (plan == null || plan.belowMinLot) {
      return _say(
        'Even the smallest lot risks ${formatCurrency(plan?.minLotRisk ?? 0, widget.currency)} '
        'with this stop. Tighten the stop or risk more.',
      );
    }
    _lots.text = formatNumber(plan.lots, maxDecimals: 3);
    _say(
      'Lot size set to ${formatNumber(plan.lots, maxDecimals: 3)} '
      '(risk ${formatCurrency(plan.riskAtStop, widget.currency)}).',
    );
  }

  Future<void> _pickShot({required bool entry}) async {
    try {
      final img = await pickImage();
      if (img == null) return;
      setState(() {
        if (entry) {
          if (_entryPath != null) _toDelete.add(_entryPath!);
          _entryPath = null;
          _entryBytes = img.bytes;
          _entryType = img.contentType;
        } else {
          if (_exitPath != null) _toDelete.add(_exitPath!);
          _exitPath = null;
          _exitBytes = img.bytes;
          _exitType = img.contentType;
        }
      });
    } on FormatException catch (e) {
      if (mounted) _say(e.message);
    } catch (_) {
      if (mounted) _say('Could not open that image.');
    }
  }

  void _removeShot({required bool entry}) {
    setState(() {
      if (entry) {
        if (_entryPath != null) _toDelete.add(_entryPath!);
        _entryPath = null;
        _entryBytes = null;
      } else {
        if (_exitPath != null) _toDelete.add(_exitPath!);
        _exitPath = null;
        _exitBytes = null;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_closed && _closedAt.isBefore(_opened)) {
      return _say('Close time must be after open time');
    }
    final pip = _pipSize;
    final pv = _pipValue;
    if (pip == null || pv == null) {
      return _say(
        'The pip value could not be worked out. Check the instrument and entry price.',
      );
    }

    if (!await _checkGuardrails(_preview())) return;
    if (!mounted) return;

    setState(() => _saving = true);
    try {
      final media = MediaService.instance;
      final stamp = DateTime.now().millisecondsSinceEpoch;
      var entryPath = _entryPath;
      var exitPath = _exitPath;
      if (_entryBytes != null) {
        entryPath = await media.upload(
          bytes: _entryBytes!,
          folder: 'trades/$_tradeId',
          name: 'entry-$stamp',
          contentType: _entryType ?? 'image/jpeg',
        );
      }
      if (_exitBytes != null) {
        exitPath = await media.upload(
          bytes: _exitBytes!,
          folder: 'trades/$_tradeId',
          name: 'exit-$stamp',
          contentType: _exitType ?? 'image/jpeg',
        );
      }
      for (final p in _toDelete) {
        media.remove(p);
      }

      final tags = _tags.text
          .split(',')
          .map((s) => s.trim().toLowerCase())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();
      final trade = Trade(
        id: _tradeId,
        symbol:
            (_inst?.symbol ??
            _symbol.text.trim().toUpperCase().replaceAll('/', '')),
        direction: _direction,
        entryPrice: parseNumber(_entry.text)!,
        lotSize: parseNumber(_lots.text)!,
        pipSize: pip,
        pipValue: pv,
        openedAt: _opened,
        stopLoss: parseNumber(_sl.text),
        takeProfit: parseNumber(_tp.text),
        commission: parseNumber(_commission.text, amount: true) ?? 0,
        swap: _closed ? (parseNumber(_swap.text, amount: true) ?? 0) : 0,
        exitPrice: _closed ? parseNumber(_exit.text) : null,
        profit: _closed ? parseNumber(_profit.text, amount: true) : null,
        closedAt: _closed ? _closedAt : null,
        strategy: _strategy.text.trim(),
        tags: tags,
        emotion: _emotion,
        followedPlan: _planFollowed,
        mistakes: [
          ..._mistakes,
          if (_brokeLimits && !_mistakes.contains('Broke my limits'))
            'Broke my limits',
        ],
        ruleChecks: _ruleChecksToSave(),
        rating: _rating,
        notes: _notes.text.trim(),
        entryImage: entryPath,
        exitImage: exitPath,
      );
      if (!mounted) return;
      Navigator.of(context).pop(trade);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _say(
          'Could not upload a screenshot. Check your connection and try again.',
        );
      }
    }
  }

  // ---------- small UI helpers ----------
  Widget _num(
    String label,
    TextEditingController c,
    String? Function(String?)? validator, {
    String? hint,
    String? suffix,
    bool signed = false,
  }) {
    return TextFormField(
      controller: c,
      keyboardType: TextInputType.numberWithOptions(
        decimal: true,
        signed: signed,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
      ),
      validator: validator,
    );
  }

  Widget _row(Widget a, Widget b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 12),
      Expanded(child: b),
    ],
  );

  Widget _dateField(String label, DateTime value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(formatDateTime(value)),
      ),
    );
  }

  Widget _specCard(BuildContext context, Instrument i, double? pv) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final cur = widget.currency;

    Widget kv(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(k, style: TextStyle(color: muted)),
          ),
          Expanded(
            flex: 3,
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${i.name} · ${i.assetClass.label}',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          kv('1 lot =', i.contractLabel),
          kv('Pip', i.pipDescription),
          kv(
            'Pip value (1 lot)',
            pv == null
                ? 'enter the rate below'
                : '${currencySymbol(cur)}${formatNumber(pv, maxDecimals: 4)}',
          ),
          kv(
            'Min lot / step',
            '${formatNumber(i.minLot, maxDecimals: 3)} / ${formatNumber(i.lotStep, maxDecimals: 3)}',
          ),
          if (i.verifySpec)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Contract sizes for metals, energies, indices and yields differ '
                'between brokers. Check your broker\'s specification and use '
                'Advanced below to override.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.orange,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final theme = Theme.of(context);
    final cur = widget.currency;
    final sym = currencySymbol(cur).trim();
    final p = _preview();
    final inst = _inst;
    final pv = _pipValue;
    final custom = inst == null && _symbol.text.trim().length >= 2;

    String money(double v) => formatCurrency(v, cur);
    final previewRows = <(String, String)>[
      if (p.riskAmount != null)
        (
          'Amount at risk',
          '${money(p.riskAmount!)}${p.riskPct != null ? ' (${p.riskPct!.toStringAsFixed(2)}% of balance)' : ''}',
        ),
      if (p.riskPips != null)
        ('Stop distance', '${p.riskPips!.toStringAsFixed(1)} pips'),
      if (p.plannedRR != null)
        ('Planned R : R', '1 : ${p.plannedRR!.toStringAsFixed(2)}'),
      if (p.resultPips != null)
        ('Result', '${p.resultPips!.toStringAsFixed(1)} pips'),
      if (p.estNet != null) ('Estimated net P/L', formatMoney(p.estNet!, cur)),
      if (p.rMultiple != null)
        ('R-multiple', '${p.rMultiple!.toStringAsFixed(2)}R'),
      if (pv != null) ('Pip value used', '${money(pv)} per pip, 1 lot'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'New trade' : 'Edit trade'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (widget.existing == null) const GuardrailBanner(),
                AppCard(
                  title: 'Instrument',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InstrumentPicker(
                        controller: _symbol,
                        validator: _vSymbol,
                        onSelected: _pickInstrument,
                      ),
                      if (inst != null) ...[gap, _specCard(context, inst, pv)],
                      gap,
                      SegmentedButton<TradeDirection>(
                        segments: const [
                          ButtonSegment(
                            value: TradeDirection.buy,
                            label: Text('Buy'),
                            icon: Icon(Icons.trending_up),
                          ),
                          ButtonSegment(
                            value: TradeDirection.sell,
                            label: Text('Sell'),
                            icon: Icon(Icons.trending_down),
                          ),
                        ],
                        selected: {_direction},
                        onSelectionChanged: (s) =>
                            setState(() => _direction = s.first),
                      ),
                    ],
                  ),
                ),
                gap,
                AppCard(
                  title: 'Plan',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _row(
                        _num('Entry price', _entry, _vPrice),
                        _num('Lot size', _lots, _vPositive),
                      ),
                      gap,
                      _row(
                        _num('Stop loss', _sl, _vStop, hint: 'for R and risk'),
                        _num('Take profit', _tp, _vTarget, hint: 'optional'),
                      ),
                      gap,
                      _row(
                        _num('Risk %', _riskPct, null, suffix: '%'),
                        SizedBox(
                          height: 56,
                          child: FilledButton.tonalIcon(
                            onPressed: _sizeFromRisk,
                            icon: const Icon(Icons.auto_fix_high, size: 18),
                            label: const Text('Set lot size'),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Fills the lot size so the stop loss risks this % of your balance.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      gap,
                      _num(
                        'Commission (total)',
                        _commission,
                        _vCost,
                        suffix: sym,
                        hint: 'round turn, 0 if none',
                      ),
                      if (_needsRate && inst != null) ...[
                        gap,
                        _num(
                          '1 ${inst.quote} = ? $cur',
                          _rate,
                          _vRate,
                          hint: 'needed to value a pip',
                        ),
                      ],
                      gap,
                      _dateField('Opened', _opened, () async {
                        final d = await pickDateTime(context, _opened);
                        if (d != null) setState(() => _opened = d);
                      }),
                    ],
                  ),
                ),
                gap,
                AppCard(
                  title: 'Status',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: false,
                            label: Text('Open'),
                            icon: Icon(Icons.hourglass_top),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text('Closed'),
                            icon: Icon(Icons.check_circle_outline),
                          ),
                        ],
                        selected: {_closed},
                        onSelectionChanged: (s) =>
                            setState(() => _closed = s.first),
                      ),
                      if (!_closed)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            'Save it now. When the trade ends, open the Journal and tap TP hit, SL hit, Break-even or Close.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      if (_closed) ...[
                        gap,
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            ActionChip(
                              avatar: const Icon(Icons.flag, size: 16),
                              label: const Text('Hit TP'),
                              onPressed: () {
                                final v = parseNumber(_tp.text);
                                if (v == null) {
                                  return _say('Enter a take profit first.');
                                }
                                _exit.text = formatNumber(v);
                              },
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.block, size: 16),
                              label: const Text('Hit SL'),
                              onPressed: () {
                                final v = parseNumber(_sl.text);
                                if (v == null) {
                                  return _say('Enter a stop loss first.');
                                }
                                _exit.text = formatNumber(v);
                              },
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.drag_handle, size: 16),
                              label: const Text('Break-even'),
                              onPressed: () {
                                final v = parseNumber(_entry.text);
                                if (v == null) {
                                  return _say('Enter the entry price first.');
                                }
                                _exit.text = formatNumber(v);
                              },
                            ),
                          ],
                        ),
                        gap,
                        _row(
                          _num('Exit price', _exit, _vPrice),
                          _num(
                            'Swap',
                            _swap,
                            _vAny,
                            suffix: sym,
                            hint: '-1.20',
                            signed: true,
                          ),
                        ),
                        gap,
                        _dateField('Closed', _closedAt, () async {
                          final d = await pickDateTime(context, _closedAt);
                          if (d != null) setState(() => _closedAt = d);
                        }),
                        gap,
                        _num(
                          'Net P/L (after costs)',
                          _profit,
                          _vProfit,
                          suffix: sym,
                          hint: 'from your broker statement',
                          signed: true,
                        ),
                        if (p.estNet != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => _profit.text = p.estNet!
                                  .toStringAsFixed(currencyDecimals(cur)),
                              icon: const Icon(Icons.auto_fix_high),
                              label: Text(
                                'Use estimate (${formatMoney(p.estNet!, cur)})',
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                gap,
                if (previewRows.isEmpty)
                  Text(
                    'Fill in the symbol, entry, lot size and stop loss to see your '
                    'exact risk and R-multiple here.',
                    style: theme.textTheme.bodySmall,
                  )
                else
                  ResultCard(title: 'Trade summary', rows: previewRows),
                if (_sl.text.trim().isEmpty && _entry.text.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'No stop loss yet, so risk and R-multiple cannot be calculated.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.orange,
                      ),
                    ),
                  ),
                if (p.riskPct != null &&
                    p.riskPct! >
                        (Workspace.current?.risk.limits.maxRiskPct ?? 2))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      Workspace.current?.risk.limits.maxRiskPct == null
                          ? 'This trade risks ${p.riskPct!.toStringAsFixed(1)}% of your balance, '
                                'above the 1 to 2% many traders use as a ceiling.'
                          : 'This trade risks ${p.riskPct!.toStringAsFixed(1)}%, above the '
                                '${formatNumber(Workspace.current!.risk.limits.maxRiskPct!, maxDecimals: 2)}% limit you set.',
                      style: const TextStyle(color: Colors.orange),
                    ),
                  ),
                gap,
                AppCard(
                  padding: EdgeInsets.zero,
                  child: ExpansionTile(
                    key: ValueKey('adv-$custom'),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    initiallyExpanded: custom,
                    title: const Text('Advanced: pip size and pip value'),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    children: [
                      _row(
                        TextFormField(
                          controller: _pipSizeO,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Pip size',
                            hintText: inst == null
                                ? '0.0001'
                                : 'auto: ${formatNumber(inst.pipSize)}',
                          ),
                        ),
                        TextFormField(
                          controller: _pipValueO,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Pip value ($sym / lot)',
                            hintText: pv == null
                                ? 'from your broker'
                                : 'auto: ${formatNumber(pv, maxDecimals: 4)}',
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Leave blank to use the automatic values. Fill them in if '
                        'your broker defines a pip or contract size differently, '
                        'or for a symbol that is not in the list.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                gap,
                AppCard(
                  title: 'Screenshots',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Shot(
                        label: 'Entry chart',
                        path: _entryPath,
                        bytes: _entryBytes,
                        onPick: () => _pickShot(entry: true),
                        onRemove: () => _removeShot(entry: true),
                      ),
                      gap,
                      _Shot(
                        label: 'Exit chart',
                        path: _exitPath,
                        bytes: _exitBytes,
                        onPick: () => _pickShot(entry: false),
                        onRemove: () => _removeShot(entry: false),
                      ),
                    ],
                  ),
                ),
                gap,
                AppCard(
                  title: 'Review',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _strategy,
                        decoration: const InputDecoration(
                          labelText: 'Strategy / setup',
                          hintText: 'Breakout, supply and demand, ...',
                        ),
                      ),
                      if (widget.strategies.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final s in widget.strategies)
                              ActionChip(
                                label: Text(s),
                                onPressed: () => _strategy.text = s,
                              ),
                          ],
                        ),
                      ],
                      gap,
                      TextFormField(
                        controller: _tags,
                        decoration: const InputDecoration(
                          labelText: 'Tags',
                          hintText: 'london, news, trend (comma separated)',
                        ),
                      ),
                      gap,
                      Text(
                        'How did you feel?',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final e in Emotion.values)
                            ChoiceChip(
                              label: Text(e.label),
                              selected: _emotion == e,
                              onSelected: (sel) =>
                                  setState(() => _emotion = sel ? e : null),
                            ),
                        ],
                      ),
                      gap,
                      ..._planWidgets(context),
                      Text('Any mistakes?', style: theme.textTheme.labelLarge),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final m in _mistakeOptions)
                            FilterChip(
                              label: Text(m),
                              selected: _mistakes.contains(m),
                              onSelected: (v) => setState(() {
                                if (v) {
                                  _mistakes.add(m);
                                } else {
                                  _mistakes.remove(m);
                                }
                              }),
                            ),
                        ],
                      ),
                      gap,
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('Execution rating'),
                          const SizedBox(width: 8),
                          for (var i = 1; i <= 5; i++)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(
                                () => _rating = _rating == i ? 0 : i,
                              ),
                              icon: Icon(
                                i <= _rating ? Icons.star : Icons.star_border,
                              ),
                            ),
                        ],
                      ),
                      gap,
                      TextFormField(
                        controller: _notes,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Notes',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: Text(_closed ? 'Save trade' : 'Save open trade'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Shot extends StatelessWidget {
  const _Shot({
    required this.label,
    required this.path,
    required this.bytes,
    required this.onPick,
    required this.onRemove,
  });

  final String label;
  final String? path;
  final Uint8List? bytes;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final has = bytes != null || path != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
            if (has) ...[
              TextButton(onPressed: onPick, child: const Text('Replace')),
              TextButton(onPressed: onRemove, child: const Text('Remove')),
            ],
          ],
        ),
        const SizedBox(height: 8),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: has
              ? () => showImageViewer(context, path: path, bytes: bytes)
              : onPick,
          child: Container(
            height: 170,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor),
              color: theme.colorScheme.onSurface.withValues(alpha: 0.03),
            ),
            clipBehavior: Clip.antiAlias,
            child: !has
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 32,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: 8),
                      const Text('Add screenshot'),
                    ],
                  )
                : (bytes != null
                      ? Image.memory(
                          bytes!,
                          fit: BoxFit.cover,
                          width: double.infinity,
                        )
                      : StorageImage(path: path!)),
          ),
        ),
      ],
    );
  }
}
