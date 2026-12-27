import 'package:material_ui/material_ui.dart';

import '../data/trade_store.dart';
import '../models/trade.dart';
import '../theme/app_theme.dart';
import '../utils/analytics.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/charts.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/pnl_calendar.dart';
import '../widgets/stat_card.dart';
import '../models/cash_flow.dart';

enum _Period { all, d7, d30, d90, ytd }

const _periodLabels = {
  _Period.all: 'All time',
  _Period.d7: '7 days',
  _Period.d30: '30 days',
  _Period.d90: '90 days',
  _Period.ytd: 'This year',
};

class _Grouping {
  const _Grouping(this.key, {this.order});
  final String Function(Trade) key;
  final int Function(String)? order;
}

final _groupings = <String, _Grouping>{
  'Strategy': _Grouping((Trade t) => t.strategy.isEmpty ? 'No strategy' : t.strategy),
  'Pair': _Grouping((Trade t) => t.symbol),
  'Weekday': _Grouping(weekdayOf, order: weekdayNames.indexOf),
  'Session': _Grouping((Trade t) => sessionOf(t.openedAt), order: sessionNames.indexOf),
  'Direction': _Grouping((Trade t) => t.direction == TradeDirection.buy ? 'Buy' : 'Sell'),
};

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.store, this.onAddTrade});

  final TradeStore store;
  final VoidCallback? onAddTrade;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  _Period _period = _Period.all;
  bool _dailyBars = true;
  String _group = 'Strategy';

  DateTime? _start() {
    final n = DateTime.now();
    return switch (_period) {
      _Period.all => null,
      _Period.d7 => DateTime(n.year, n.month, n.day - 6),
      _Period.d30 => DateTime(n.year, n.month, n.day - 29),
      _Period.d90 => DateTime(n.year, n.month, n.day - 89),
      _Period.ytd => DateTime(n.year, 1, 1),
    };
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (store.error != null) {
            return ErrorState(message: store.error!, onRetry: store.load);
          }
          final closedAll = store.trades.where((t) => t.isClosed).toList();
          if (closedAll.isEmpty) {
            return EmptyState(
              icon: Icons.insights,
              title: 'Your dashboard is waiting',
              message: 'Log your first closed trade and your performance '
                  'stats, equity curve and calendar will appear here.',
              actionLabel: 'Add a trade',
              onAction: widget.onAddTrade,
            );
          }

                    final start = _start();
          var before = store.startingBalance;
          final inPeriod = <Trade>[];
          for (final t in closedAll) {
            if (start != null && t.date.isBefore(start)) {
              before += t.profit ?? 0;
            } else {
              inPeriod.add(t);
            }
          }
          final flowsInPeriod = <CashFlow>[];
          for (final f in store.flows) {
            if (start != null && f.occurredAt.isBefore(start)) {
              before += f.signed;
            } else {
              flowsInPeriod.add(f);
            }
          }
          final a = Analytics.from(
            inPeriod,
            startingBalance: before,
            flows: flowsInPeriod,
          );
          final openCount = store.trades.length - closedAll.length;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final p in _Period.values) ...[
                          ChoiceChip(
                            label: Text(_periodLabels[p]!),
                            selected: _period == p,
                            onSelected: (_) => setState(() => _period = p),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (a.count == 0)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: Text('No closed trades in this period.')),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, c) => _content(context, a, store, openCount, c.maxWidth >= 900),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _stack(List<Widget> items) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            items[i],
          ],
        ],
      );

  Widget _content(BuildContext context, Analytics a, TradeStore store, int openCount, bool wide) {
    final theme = Theme.of(context);
    final cur = store.currency;
    final muted = theme.colorScheme.onSurfaceVariant;
    String money(double v) => formatMoney(v, cur);

    // ---------- headline ----------
    final net = a.netProfit;
    final netColor = net >= 0 ? AppTheme.profit : AppTheme.loss;
    final hero = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Net P&L', style: theme.textTheme.labelLarge?.copyWith(color: muted)),
          const SizedBox(height: 6),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                money(net),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: netColor,
                ),
              ),
              if (a.returnPct != null)
                _Pill(formatPercent(a.returnPct!, signed: true), netColor),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Balance ${formatCurrency(a.endingBalance, cur)} · ${a.count} closed trades'
            '${openCount > 0 ? ' · $openCount open' : ''}',
            style: TextStyle(color: muted),
          ),
        ],
      ),
    );

    final pf = a.profitFactor;
    final disc = a.discipline;
    final kpis = GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.45,
      ),
      children: [
        StatCard(
          label: 'Win rate',
          value: '${a.winRate.toStringAsFixed(1)}%',
          caption: 'W ${a.wins} · L ${a.losses} · BE ${a.breakeven}',
        ),
        StatCard(
          label: 'Profit factor',
          value: pf == null ? (a.grossProfit > 0 ? '∞' : '—') : pf.toStringAsFixed(2),
          caption: 'gross profit ÷ gross loss',
        ),
        StatCard(
          label: 'Expectancy',
          value: money(a.expectancy),
          color: a.expectancy >= 0 ? AppTheme.profit : AppTheme.loss,
          caption: 'average per trade',
        ),
        StatCard(
          label: 'Average R',
          value: a.avgR == null ? '—' : '${a.avgR!.toStringAsFixed(2)}R',
          caption: a.rCount == 0 ? 'needs stop losses' : 'total ${a.totalR.toStringAsFixed(1)}R',
        ),
        StatCard(
          label: 'Average win',
          value: money(a.avgWin),
          color: AppTheme.profit,
          caption: a.largestWin == null ? null : 'best ${money(a.largestWin!)}',
        ),
        StatCard(
          label: 'Average loss',
          value: a.losses == 0 ? '—' : money(-a.avgLoss),
          color: AppTheme.loss,
          caption: a.largestLoss == null ? null : 'worst ${money(a.largestLoss!)}',
        ),
        StatCard(
          label: 'Payoff ratio',
          value: a.payoff == null ? '—' : a.payoff!.toStringAsFixed(2),
          caption: 'avg win ÷ avg loss',
        ),
        StatCard(
          label: 'Max drawdown',
          value: a.maxDrawdown == 0 ? '0%' : '-${a.maxDrawdownPct.toStringAsFixed(1)}%',
          color: a.maxDrawdown == 0 ? null : AppTheme.loss,
          caption: 'now ${a.currentDrawdownPct.toStringAsFixed(1)}%',
        ),
        StatCard(
          label: 'Discipline',
          value: disc == null ? '—' : '${disc.toStringAsFixed(0)}/100',
          color: disc == null
              ? null
              : (disc >= 80 ? AppTheme.profit : (disc >= 60 ? Colors.orange : AppTheme.loss)),
          caption: 'see breakdown',
        ),
        StatCard(
          label: 'Avg hold time',
          value: a.avgHoldMinutes == null ? '—' : formatDuration(a.avgHoldMinutes!),
        ),
        StatCard(
          label: 'Open risk',
          value: store.openRisk == 0 ? '—' : formatCurrency(store.openRisk, cur),
          color: store.openRisk == 0 ? null : Colors.orange,
          caption: store.currentBalance > 0 && store.openRisk > 0
              ? '${(store.openRisk / store.currentBalance * 100).toStringAsFixed(1)}% of balance · $openCount open'
              : '$openCount open trade${openCount == 1 ? '' : 's'}',
        ),
      ],
    );

    // ---------- equity ----------
    final curve = [a.startingBalance, ...a.equity.map((e) => e.balance)];
    final up = a.endingBalance >= a.startingBalance;
    final equity = AppCard(
      title: 'Equity curve',
      trailing: Text(
        '${formatCurrency(a.startingBalance, cur)} → ${formatCurrency(a.endingBalance, cur)}',
        style: theme.textTheme.bodySmall?.copyWith(color: muted),
      ),
      child: a.count < 2
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('Log at least two closed trades to draw your curve.')),
            )
          : Column(
              children: [
                EquityChart(
                  values: curve,
                  baseline: a.startingBalance,
                  color: up ? AppTheme.profit : AppTheme.loss,
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(formatDate(a.equity.first.date), style: theme.textTheme.bodySmall),
                    Text(formatDate(a.equity.last.date), style: theme.textTheme.bodySmall),
                  ],
                ),
              ],
            ),
    );

    // ---------- win rate ring ----------
    Widget legend(String label, String value, Color c) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: TextStyle(color: muted))),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        );
    final winCard = AppCard(
      title: 'Win rate',
      child: Row(
        children: [
          RingGauge(
            value: a.winRate / 100,
            color: a.winRate >= 50 ? AppTheme.profit : Colors.orange,
            size: 110,
            child: Text(
              '${a.winRate.toStringAsFixed(0)}%',
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                legend('Wins', '${a.wins}', AppTheme.profit),
                legend('Losses', '${a.losses}', AppTheme.loss),
                legend('Breakeven', '${a.breakeven}', muted),
              ],
            ),
          ),
        ],
      ),
    );

    // ---------- discipline ----------
    Widget meter(String label, double pct) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
                  Text('${pct.toStringAsFixed(0)}%', style: theme.textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct / 100,
                  minHeight: 6,
                  color: pct >= 80 ? AppTheme.profit : (pct >= 60 ? Colors.orange : AppTheme.loss),
                ),
              ),
            ],
          ),
        );
    final discipline = AppCard(
      title: 'Discipline score',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RingGauge(
                value: (disc ?? 0) / 100,
                color: (disc ?? 0) >= 80 ? AppTheme.profit : ((disc ?? 0) >= 60 ? Colors.orange : AppTheme.loss),
                size: 96,
                strokeWidth: 10,
                child: Text(disc == null ? '—' : disc.toStringAsFixed(0), style: theme.textTheme.titleLarge),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Average of three checks on every closed trade: followed '
                  'your plan (40), had a stop loss (30) and no execution '
                  'mistakes (30).',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            ],
          ),
          meter('Followed the plan', a.planRate),
          meter('Stop loss set', a.stopRate),
          meter('No mistakes tagged', a.cleanRate),
        ],
      ),
    );

    // ---------- calendar ----------
    final calendar = AppCard(
      title: 'P&L calendar',
      child: PnlCalendar(daily: a.daily, currency: cur),
    );

    // ---------- bars ----------
    final today = DateTime.now();
    final bars = _dailyBars ? a.dailyBars(today) : a.weeklyBars(today);
    final barsCard = AppCard(
      title: _dailyBars ? 'Daily P&L · last 30 days' : 'Weekly P&L · last 12 weeks',
      trailing: SegmentedButton<bool>(
        showSelectedIcon: false,
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: const [
          ButtonSegment(value: true, label: Text('Daily')),
          ButtonSegment(value: false, label: Text('Weekly')),
        ],
        selected: {_dailyBars},
        onSelectionChanged: (s) => setState(() => _dailyBars = s.first),
      ),
      child: bars.every((v) => v == 0)
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('No closed trades in this window.')),
            )
          : Column(
              children: [
                PnlBars(values: bars, positive: AppTheme.profit, negative: AppTheme.loss),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Total ${money(bars.fold<double>(0, (s, v) => s + v))}',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                ),
              ],
            ),
    );

    // ---------- breakdown ----------
    final g = _groupings[_group]!;
    final breakdown = AppCard(
      title: 'Performance comparison',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final k in _groupings.keys)
                ChoiceChip(
                  label: Text(k),
                  selected: _group == k,
                  onSelected: (_) => setState(() => _group = k),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _BreakdownTable(rows: a.breakdown(g.key, order: g.order), currency: cur),
          if (_group == 'Session')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Sessions are approximate, based on the time you opened the trade (UTC).',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );

    // ---------- psychology ----------
    final emotions = a.breakdown((t) => t.emotion?.label ?? 'Not recorded');
    final mistakes = a.mistakeBreakdown();
    final psychology = AppCard(
      title: 'Psychology',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Results by how you felt', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          _BreakdownTable(rows: emotions, currency: cur),
          const SizedBox(height: 20),
          Text('What your mistakes cost', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          if (mistakes.isEmpty)
            Text(
              'No mistakes tagged yet. Tag them in the trade form to see what they cost.',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            )
          else
            _BreakdownTable(rows: mistakes, currency: cur),
        ],
      ),
    );

    // ---------- records ----------
    Widget kv(String k, String v, [Color? c]) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(child: Text(k, style: TextStyle(color: muted))),
              Text(v, style: TextStyle(fontWeight: FontWeight.w700, color: c)),
            ],
          ),
        );
    final bestDay = a.bestDay;
    final worstDay = a.worstDay;
    final records = AppCard(
      title: 'Records',
      child: Column(
        children: [
          kv('Best day',
              bestDay == null ? '—' : '${formatDayLabel(bestDay.key)}  ${money(bestDay.value)}',
              AppTheme.profit),
          kv('Worst day',
              worstDay == null ? '—' : '${formatDayLabel(worstDay.key)}  ${money(worstDay.value)}',
              worstDay != null && worstDay.value < 0 ? AppTheme.loss : null),
          const Divider(height: 16),
          kv('Longest win streak', '${a.bestStreak}'),
          kv('Longest losing streak', '${a.worstStreak}'),
          kv('Current streak', streakLabel(a.currentStreak)),
        ],
      ),
    );

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: _stack([hero, kpis, equity, breakdown, psychology])),
          const SizedBox(width: 16),
          Expanded(flex: 2, child: _stack([winCard, discipline, calendar, barsCard, records])),
        ],
      );
    }
    return _stack([hero, kpis, equity, winCard, discipline, calendar, barsCard, breakdown, psychology, records]);
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
      );
}

class _BreakdownTable extends StatelessWidget {
  const _BreakdownTable({required this.rows, required this.currency});

  final List<BreakdownRow> rows;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final head = theme.textTheme.labelSmall?.copyWith(color: muted);
    const body = TextStyle(fontSize: 13);

    Widget cell(int flex, Widget child, {Alignment align = Alignment.centerRight}) =>
        Expanded(flex: flex, child: Align(alignment: align, child: child));

    if (rows.isEmpty) return const Text('Nothing to show yet.');
    return Column(
      children: [
        Row(
          children: [
            cell(4, Text('NAME', style: head), align: Alignment.centerLeft),
            cell(2, Text('TRADES', style: head)),
            cell(2, Text('WIN %', style: head)),
            cell(3, Text('NET', style: head)),
            cell(2, Text('AVG R', style: head)),
          ],
        ),
        const Divider(height: 12),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                cell(
                  4,
                  Text(r.name, style: body.copyWith(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                  align: Alignment.centerLeft,
                ),
                cell(2, Text('${r.count}', style: body)),
                cell(2, Text('${r.winRate.toStringAsFixed(0)}%', style: body)),
                cell(
                  3,
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatMoney(r.net, currency),
                      style: body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: r.net == 0 ? null : (r.net > 0 ? AppTheme.profit : AppTheme.loss),
                      ),
                    ),
                  ),
                ),
                cell(2, Text(r.avgR == null ? '—' : '${r.avgR!.toStringAsFixed(1)}R', style: body)),
              ],
            ),
          ),
      ],
    );
  }
}