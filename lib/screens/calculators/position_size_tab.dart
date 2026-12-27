import 'package:material_ui/material_ui.dart';

import '../../models/instrument.dart';
import '../../models/trade.dart';
import '../../utils/formatters.dart';
import '../../utils/risk_engine.dart';
import '../../widgets/app_card.dart';
import '../../widgets/result_card.dart';
import '../../widgets/instrument_picker.dart';

enum _Mode { findLots, checkRisk }

class PositionSizeTab extends StatefulWidget {
  const PositionSizeTab({super.key, required this.currency, this.balance});

  final String currency;
  final double? balance;

  @override
  State<PositionSizeTab> createState() => _PositionSizeTabState();
}

class _PositionSizeTabState extends State<PositionSizeTab> {
  late final TextEditingController _balance;
  final _risk = TextEditingController(text: '1');
  final _lots = TextEditingController();
  final _entry = TextEditingController();
  final _sl = TextEditingController();
  final _tp = TextEditingController();
  final _slPips = TextEditingController();
  final _tpPips = TextEditingController();
  final _rate = TextEditingController();
  final _pvOverride = TextEditingController();
  final _spread = TextEditingController();
  final _commission = TextEditingController();
  final _lotStep = TextEditingController(text: '0.01');
  final _minLot = TextEditingController(text: '0.01');

  _Mode _mode = _Mode.findLots;
  bool _riskIsPercent = true;
  bool _byPrice = true;
  TradeDirection _direction = TradeDirection.buy;
  String? _selected;

  @override
  void initState() {
    super.initState();
    final b = widget.balance;
    _balance = TextEditingController(
      text: (b != null && b > 0) ? formatNumber(b, maxDecimals: 2) : '',
    );
  }

  @override
  void dispose() {
    for (final c in [
      _balance, _risk, _lots, _entry, _sl, _tp, _slPips, _tpPips, _rate,
      _pvOverride, _spread, _commission, _lotStep, _minLot,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _money(double v) => formatCurrency(v, widget.currency);

  int _decimals(double step) {
    final s = step.toString();
    final i = s.indexOf('.');
    if (i < 0) return 0;
    final d = s.substring(i + 1);
    return d == '0' ? 0 : d.length;
  }

  Widget _field(
    String label,
    TextEditingController c, {
    String? suffix,
    String? hint,
  }) {
    return TextField(
      controller: c,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label, suffixText: suffix, hintText: hint),
      onChanged: (_) => setState(() {}),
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

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final theme = Theme.of(context);
    final cur = widget.currency;
    final sym = currencySymbol(cur).trim();

    final inst = _selected == null ? null : Instrument.bySymbol(_selected!);
    final price = parseNumber(_entry.text);
    final balance = parseNumber(_balance.text, amount: true);

    // ---- pip value: manual override wins, otherwise derived ----
    final manualPv = parseNumber(_pvOverride.text, amount: true);
    double? autoPv;
    if (inst != null && price != null && price > 0) {
      autoPv = inst.pipValue(
        accountCurrency: cur,
        price: price,
        quoteToAccountRate: parseNumber(_rate.text),
      );
    }
    final usingManual = manualPv != null && manualPv > 0;
    final pv = usingManual ? manualPv : autoPv;
    final needsRate = inst != null &&
        price != null &&
        autoPv == null &&
        !usingManual &&
        inst.quote != cur &&
        inst.base != cur;

    // ---- distances in pips ----
    double? slPips;
    double? tpPips;
    String? warning;
    if (_byPrice) {
      final sl = parseNumber(_sl.text);
      final tp = parseNumber(_tp.text);
      final pipSize = inst?.pipSize;
      if (price != null && pipSize != null) {
        final buy = _direction == TradeDirection.buy;
        if (sl != null) {
          if (buy ? sl >= price : sl <= price) {
            warning = buy
                ? 'For a buy, the stop loss must be below the entry.'
                : 'For a sell, the stop loss must be above the entry.';
          } else {
            slPips = (price - sl).abs() / pipSize;
          }
        }
        if (tp != null && warning == null) {
          if (buy ? tp <= price : tp >= price) {
            warning = buy
                ? 'For a buy, the take profit must be above the entry.'
                : 'For a sell, the take profit must be below the entry.';
          } else {
            tpPips = (tp - price).abs() / pipSize;
          }
        }
      }
    } else {
      slPips = parseNumber(_slPips.text);
      tpPips = parseNumber(_tpPips.text);
    }

    // ---- costs and broker limits ----
    final spread = parseNumber(_spread.text) ?? 0;
    final commission = parseNumber(_commission.text, amount: true) ?? 0;
    final lotStep = parseNumber(_lotStep.text) ?? 0.01;
    final minLot = parseNumber(_minLot.text) ?? 0.01;
    final lotDecimals = _decimals(lotStep);

    // ---- plan ----
    PositionPlan? plan;
    double? riskBudget;
    if (warning == null && slPips != null && slPips > 0 && pv != null) {
      if (_mode == _Mode.findLots) {
        final r = parseNumber(_risk.text, amount: !_riskIsPercent);
        if (r != null && r > 0) {
          if (_riskIsPercent) {
            if (balance != null && balance > 0) riskBudget = balance * r / 100;
          } else {
            riskBudget = r;
          }
        }
        if (riskBudget != null) {
          plan = planPosition(
            riskAmount: riskBudget,
            stopPips: slPips,
            pipValue: pv,
            targetPips: tpPips,
            spreadPips: spread,
            commissionPerLot: commission,
            lotStep: lotStep,
            minLot: minLot,
          );
        }
      } else {
        final lots = parseNumber(_lots.text);
        if (lots != null) {
          plan = riskForLots(
            lots: lots,
            stopPips: slPips,
            pipValue: pv,
            targetPips: tpPips,
            spreadPips: spread,
            commissionPerLot: commission,
            minLot: minLot,
          );
        }
      }
    }

    String pct(double amount) => (balance != null && balance > 0)
        ? ' (${(amount / balance * 100).toStringAsFixed(2)}% of balance)'
        : '';

    // ---- result widget ----
    Widget result;
    if (warning != null) {
      result = Text(warning, style: TextStyle(color: theme.colorScheme.error));
    } else if (inst == null) {
      result = const Text('Pick an instrument to start.');
    } else if (plan == null) {
      result = const Text(
        'Fill in the highlighted fields above to see your position size and risk.',
      );
    } else if (plan.belowMinLot) {
      result = Text(
        'Even the smallest lot (${minLot.toStringAsFixed(lotDecimals)}) would '
        'risk ${_money(plan.minLotRisk)} with this stop, which is more than '
        'your budget of ${_money(plan.riskBudget ?? 0)}. Tighten the stop or '
        'raise your risk.',
        style: TextStyle(color: theme.colorScheme.error),
      );
    } else {
      final rows = <(String, String)>[
        if (_mode == _Mode.findLots)
          ('Lot size', plan.lots.toStringAsFixed(lotDecimals))
        else
          ('Risk if stopped out', _money(plan.riskAtStop)),
        if (_mode == _Mode.findLots)
          ('Risk if stopped out', '${_money(plan.riskAtStop)}${pct(plan.riskAtStop)}')
        else if (balance != null && balance > 0)
          ('Share of balance', '${(plan.riskAtStop / balance * 100).toStringAsFixed(2)}%'),
        if (plan.riskBudget != null) ('Risk budget', _money(plan.riskBudget!)),
        ('Stop distance',
            '${slPips!.toStringAsFixed(1)} pips${spread > 0 ? ' + ${formatNumber(spread, maxDecimals: 2)} spread' : ''}'),
        ('Pip value (1 lot)',
            '${_money(plan.pipValue)} · ${usingManual ? 'manual' : 'auto'}'),
        if (plan.spreadCost + plan.commissionCost > 0)
          ('Costs included', _money(plan.spreadCost + plan.commissionCost)),
        if (tpPips != null) ('Target distance', '${tpPips.toStringAsFixed(1)} pips'),
        if (plan.rewardAtTarget != null)
          ('Potential reward (net of costs)', _money(plan.rewardAtTarget!)),
        if (plan.riskReward != null && plan.riskReward! > 0)
          ('Risk : Reward', '1 : ${plan.riskReward!.toStringAsFixed(2)}'),
      ];
      result = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ResultCard(
            title: _mode == _Mode.findLots ? 'Your position' : 'Your risk',
            rows: rows,
            bigFirst: true,
          ),
          if (plan.riskReward != null && plan.riskReward! <= 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Your target is closer than your trading costs, so it cannot make a profit.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
        ],
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<_Mode>(
              segments: const [
                ButtonSegment(value: _Mode.findLots, label: Text('Find lot size')),
                ButtonSegment(value: _Mode.checkRisk, label: Text('Check my risk')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
            gap,
            AppCard(
              title: 'Instrument',
              child: InstrumentPicker(
                onChanged: (i) => setState(() => _selected = i?.symbol),
              ),
            ),
            gap,
            AppCard(
              title: 'Trade setup',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Chart prices')),
                      ButtonSegment(value: false, label: Text('Pips')),
                    ],
                    selected: {_byPrice},
                    onSelectionChanged: (s) => setState(() => _byPrice = s.first),
                  ),
                  gap,
                  if (_byPrice) ...[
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
                      onSelectionChanged: (s) => setState(() => _direction = s.first),
                    ),
                    gap,
                    _field('Entry price', _entry),
                    gap,
                    _row(
                      _field('Stop loss price', _sl),
                      _field('Take profit price', _tp, hint: 'optional'),
                    ),
                  ] else ...[
                    _field('Price (used for pip value)', _entry),
                    gap,
                    _row(
                      _field('Stop loss', _slPips, suffix: 'pips'),
                      _field('Take profit', _tpPips, suffix: 'pips', hint: 'optional'),
                    ),
                  ],
                ],
              ),
            ),
            gap,
            AppCard(
              title: _mode == _Mode.findLots ? 'How much to risk' : 'Your position',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_mode == _Mode.findLots) ...[
                    SegmentedButton<bool>(
                      segments: [
                        const ButtonSegment(value: true, label: Text('% of balance')),
                        ButtonSegment(value: false, label: Text('Fixed $sym')),
                      ],
                      selected: {_riskIsPercent},
                      onSelectionChanged: (s) =>
                          setState(() => _riskIsPercent = s.first),
                    ),
                    gap,
                    _row(
                      _field('Account balance', _balance, suffix: sym),
                      _field(
                        _riskIsPercent ? 'Risk per trade' : 'Amount to risk',
                        _risk,
                        suffix: _riskIsPercent ? '%' : sym,
                      ),
                    ),
                  ] else
                    _row(
                      _field('Lot size', _lots),
                      _field('Account balance', _balance, suffix: sym),
                    ),
                ],
              ),
            ),
            if (needsRate) ...[
              gap,
              AppCard(
                title: 'One more number needed',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${inst.symbol} is quoted in ${inst.quote}, and your account is in $cur. '
                      'Enter what 1 ${inst.quote} is worth in $cur right now (read it from your chart).',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    _field('1 ${inst.quote} = ? $cur', _rate),
                  ],
                ),
              ),
            ],
            gap,
            AppCard(
              padding: EdgeInsets.zero,
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                title: const Text('Advanced: costs and broker limits'),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  _row(
                    _field('Spread', _spread, suffix: 'pips', hint: '0'),
                    _field('Commission / lot', _commission,
                        suffix: sym, hint: 'round turn'),
                  ),
                  gap,
                  _row(
                    _field('Lot step', _lotStep),
                    _field('Minimum lot', _minLot),
                  ),
                  gap,
                  _field(
                    'Pip value override ($sym per pip, 1 lot)',
                    _pvOverride,
                    hint: usingManual || autoPv == null
                        ? 'from your broker'
                        : 'auto: ${formatNumber(autoPv, maxDecimals: 4)}',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Use the override if your broker\'s contract size or pip '
                    'definition differs. It always wins over the automatic value.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            gap,
            result,
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}