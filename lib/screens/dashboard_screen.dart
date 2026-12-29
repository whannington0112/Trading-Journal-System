import 'package:material_ui/material_ui.dart';

import '../data/trade_store.dart';
import '../data/workspace.dart';
import '../models/cash_flow.dart';
import '../models/trade.dart';
import '../theme/app_theme.dart';
import '../utils/analytics.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/charts.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/guardrail_banner.dart';
import '../widgets/page_scaffold.dart';
import '../widgets/pnl_calendar.dart';
import '../widgets/stat_card.dart';
import 'trade_actions.dart';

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
  'Strategy': _Grouping(
    (Trade t) => t.strategy.isEmpty ? 'No strategy' : t.strategy,
  ),
  'Pair': _Grouping((Trade t) => t.symbol),
  'Weekday': _Grouping(weekdayOf, order: weekdayNames.indexOf),
  'Session': _Grouping(
    (Trade t) => sessionOf(t.openedAt),
    order: sessionNames.indexOf,
  ),
  'Direction': _Grouping(
    (Trade t) => t.direction == TradeDirection.buy ? 'Buy' : 'Sell',
  ),
};

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Good morning';
  if (h < 18) return 'Good afternoon';
  return 'Good evening';
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.store,
    this.onAddTrade,
    this.userName,
  });

  final TradeStore store;
  final VoidCallback? onAddTrade;
  final String? userName;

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
    final phone = MediaQuery.sizeOf(context).width < 900;
    final first = (widget.userName ?? '').trim().split(' ').first;

    return PageScaffold(
      title: 'Dashboard',
      subtitle: first.isEmpty ? _greeting() : '${_greeting()}, $first',
      floatingActionButton: phone
          ? FloatingActionButton.extended(
              heroTag: 'dashboard-log-trade',
              onPressed: () => openTradeForm(context, store),
              icon: const Icon(Icons.add),
              label: const Text('Log trade'),
            )
          : null,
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
              message:
                  'Log your first closed trade and your performance '
                  'stats, equity curve and calendar will appear here.',
              actionLabel: 'Log a trade',
              onAction:
                  widget.onAddTrade ?? () => openTradeForm(context, store),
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
              constraints: const BoxConstraints(maxWidth: 1240),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                children: [
                  const GuardrailBanner(),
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
                      child: Center(
                        child: Text('No closed trades in this period.'),
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, c) => _content(
                        context,
                        a,
                        store,
                        openCount,
                        c.maxWidth >= 900,
                      ),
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

  Widget _content(
    BuildContext context,
    Analytics a,
    TradeStore store,
    int openCount,
    bool wide,
  ) {
    final theme = Theme.of(context);
    final cur = store.currency;
    final muted = theme.colorScheme.onSurfaceVariant;
    String money(double v) => formatMoney(v, cur);

    // ---------- hero ----------
    final net = a.netProfit;
    Widget heroFact(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTheme.numeric(
            const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );

    final hero = Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B6E5C), Color(0xFF0B1B2E)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Net P&L · ${_periodLabels[_period]}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (a.returnPct != null)
                _HeroPill(formatPercent(a.returnPct!, signed: true), net >= 0),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(net),
              style: AppTheme.numeric(
                theme.textTheme.displaySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 32,
            runSpacing: 12,
            children: [
              heroFact('Balance', formatCurrency(a.endingBalance, cur)),
              heroFact('Closed trades', '${a.count}'),
              heroFact('Open trades', '$openCount'),
              if (store.openRisk > 0)
                heroFact(
                  'Open risk',
                  '${formatCurrency(store.openRisk, cur)}'
                      '${store.currentBalance > 0 ? ' (${(store.openRisk / store.currentBalance * 100).toStringAsFixed(1)}%)' : ''}',
                ),
            ],
          ),
        ],
      ),
    );

    // ---------- KPIs (8, so the grid is always even) ----------
    final pf = a.profitFactor;
    final disc = a.discipline;
    Color discColor(double d) =>
        d >= 80 ? AppTheme.profit : (d >= 60 ? AppTheme.gold : AppTheme.loss);

    final kpis = LayoutBuilder(
      builder: (context, c) => GridView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: c.maxWidth >= 640 ? 4 : 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 126,
        ),
        children: [
          StatCard(
            icon: Icons.donut_large,
            label: 'Win rate',
            value: '${a.winRate.toStringAsFixed(1)}%',
            caption: '${a.wins} wins, ${a.losses} losses',
          ),
          StatCard(
            icon: Icons.balance,
            label: 'Profit factor',
            value: pf == null
                ? (a.grossProfit > 0 ? '∞' : '—')
                : pf.toStringAsFixed(2),
            caption: 'gross profit ÷ gross loss',
          ),
          StatCard(
            icon: Icons.functions,
            label: 'Expectancy',
            value: money(a.expectancy),
            color: a.expectancy >= 0 ? AppTheme.profit : AppTheme.loss,
            caption: 'average per trade',
          ),
          StatCard(
            icon: Icons.straighten,
            label: 'Average R',
            value: a.avgR == null ? '—' : '${a.avgR!.toStringAsFixed(2)}R',
            caption: a.rCount == 0
                ? 'needs stop losses'
                : 'total ${a.totalR.toStringAsFixed(1)}R',
          ),
          StatCard(
            icon: Icons.trending_up,
            label: 'Average win',
            value: money(a.avgWin),
            color: AppTheme.profit,
            caption: a.largestWin == null
                ? null
                : 'best ${money(a.largestWin!)}',
          ),
          StatCard(
            icon: Icons.trending_down,
            label: 'Average loss',
            value: a.losses == 0 ? '—' : money(-a.avgLoss),
            color: AppTheme.loss,
            caption: a.largestLoss == null
                ? null
                : 'worst ${money(a.largestLoss!)}',
          ),
          StatCard(
            icon: Icons.south_east,
            label: 'Max drawdown',
            value: a.maxDrawdown == 0
                ? '0%'
                : '-${a.maxDrawdownPct.toStringAsFixed(1)}%',
            color: a.maxDrawdown == 0 ? null : AppTheme.loss,
            caption: 'now ${a.currentDrawdownPct.toStringAsFixed(1)}%',
          ),
          StatCard(
            icon: Icons.verified_outlined,
            label: 'Discipline',
            value: disc == null ? '—' : '${disc.toStringAsFixed(0)}/100',
            color: disc == null ? null : discColor(disc),
            caption: 'plan, stops, no mistakes',
          ),
        ],
      ),
    );

    // ---------- equity ----------
    final curve = [a.startingBalance, ...a.equity.map((e) => e.balance)];
    final up = a.endingBalance >= a.startingBalance;
    final equity = AppCard(
      title: 'Equity curve',
      subtitle:
          '${formatCurrency(a.startingBalance, cur)} to ${formatCurrency(a.endingBalance, cur)}',
      child: a.count < 2
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Log at least two closed trades to draw your curve.',
                ),
              ),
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
                    Text(
                      formatDate(a.equity.first.date),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      formatDate(a.equity.last.date),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
    );

    // ---------- win rate ----------
    Widget legend(String label, String value, Color c) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label, style: TextStyle(color: muted)),
          ),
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
            color: a.winRate >= 50 ? AppTheme.profit : AppTheme.gold,
            size: 112,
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
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
              Text(
                '${pct.toStringAsFixed(0)}%',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct / 100,
              minHeight: 6,
              color: discColor(pct),
              backgroundColor: theme.colorScheme.onSurface.withValues(
                alpha: 0.08,
              ),
            ),
          ),
        ],
      ),
    );
    final discipline = AppCard(
      title: 'Discipline score',
      subtitle: 'Plan followed 40, stop loss set 30, no mistakes 30',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              RingGauge(
                value: (disc ?? 0) / 100,
                color: discColor(disc ?? 0),
                size: 92,
                strokeWidth: 10,
                child: Text(
                  disc == null ? '—' : disc.toStringAsFixed(0),
                  style: theme.textTheme.titleLarge,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Each closed trade is scored on three checks, and this is the average.',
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

    // ---------- calendar and bars ----------
    final calendar = AppCard(
      title: 'P&L calendar',
      child: PnlCalendar(daily: a.daily, currency: cur),
    );

    final today = DateTime.now();
    final bars = _dailyBars ? a.dailyBars(today) : a.weeklyBars(today);
    final barsCard = AppCard(
      title: _dailyBars ? 'Daily P&L' : 'Weekly P&L',
      subtitle: _dailyBars ? 'Last 30 days' : 'Last 12 weeks',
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
                PnlBars(
                  values: bars,
                  positive: AppTheme.profit,
                  negative: AppTheme.loss,
                ),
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

    // ---------- comparison and psychology ----------
    final g = _groupings[_group]!;
    final breakdown = AppCard(
      title: 'Performance comparison',
      subtitle: 'Where your money is made and lost',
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
          const SizedBox(height: 14),
          _BreakdownTable(
            rows: a.breakdown(g.key, order: g.order),
            currency: cur,
          ),
          if (_group == 'Session')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Sessions are approximate, from the time you opened the trade (UTC).',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );

    final emotions = a.breakdown((t) => t.emotion?.label ?? 'Not recorded');
    final mistakes = a.mistakeBreakdown();
    final psychology = AppCard(
      title: 'Psychology',
      subtitle: 'How your state of mind affects results',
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

    final impact = a.ruleImpact(
      (id) => Workspace.current?.playbook.byId(id)?.label,
    );
    final rulesCard = impact.isEmpty
        ? null
        : AppCard(
            title: 'Rule impact',
            subtitle: 'What happens when you follow or break each rule',
            child: Column(
              children: [for (final r in impact) _RuleImpactTile(r, cur)],
            ),
          );

    // ---------- records ----------
    Widget kv(String k, String v, [Color? c]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(k, style: TextStyle(color: muted)),
          ),
          Text(
            v,
            style: AppTheme.numeric(
              TextStyle(fontWeight: FontWeight.w700, color: c),
            ),
          ),
        ],
      ),
    );
    final bestDay = a.bestDay;
    final worstDay = a.worstDay;
    final records = AppCard(
      title: 'Records',
      child: Column(
        children: [
          kv(
            'Best day',
            bestDay == null
                ? '—'
                : '${formatDayLabel(bestDay.key)}  ${money(bestDay.value)}',
            AppTheme.profit,
          ),
          kv(
            'Worst day',
            worstDay == null
                ? '—'
                : '${formatDayLabel(worstDay.key)}  ${money(worstDay.value)}',
            worstDay != null && worstDay.value < 0 ? AppTheme.loss : null,
          ),
          const Divider(height: 18),
          kv('Longest win streak', '${a.bestStreak}'),
          kv('Longest losing streak', '${a.worstStreak}'),
          kv('Current streak', streakLabel(a.currentStreak)),
          const Divider(height: 18),
          kv(
            'Payoff ratio',
            a.payoff == null ? '—' : a.payoff!.toStringAsFixed(2),
          ),
          kv(
            'Average hold time',
            a.avgHoldMinutes == null ? '—' : formatDuration(a.avgHoldMinutes!),
          ),
        ],
      ),
    );

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: _stack([
              hero,
              kpis,
              equity,
              breakdown,
              psychology,
              ?rulesCard,
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: _stack([winCard, discipline, calendar, barsCard, records]),
          ),
        ],
      );
    }
    return _stack([
      hero,
      kpis,
      equity,
      winCard,
      discipline,
      calendar,
      barsCard,
      breakdown,
      psychology,
      ?rulesCard,
      records,
    ]);
  }
}

class _RuleImpactTile extends StatelessWidget {
  const _RuleImpactTile(this.row, this.currency);

  final RuleImpactRow row;
  final String currency;

  Widget _side(
    BuildContext context,
    String title,
    BreakdownRow r,
    Color color,
  ) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.labelSmall?.copyWith(color: color),
            ),
            const SizedBox(height: 4),
            if (r.count == 0)
              Text('Never', style: theme.textTheme.bodySmall)
            else ...[
              Text(
                '${r.count} trade${r.count == 1 ? '' : 's'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '${r.winRate.toStringAsFixed(0)}% won'
                '${r.avgR == null ? '' : ', ${r.avgR!.toStringAsFixed(1)}R'}',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                formatMoney(r.net, currency),
                style: AppTheme.numeric(
                  const TextStyle(fontWeight: FontWeight.w700),
                ).copyWith(color: r.net >= 0 ? AppTheme.profit : AppTheme.loss),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(row.label, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Row(
          children: [
            _side(context, 'Followed', row.followed, AppTheme.profit),
            const SizedBox(width: 10),
            _side(context, 'Broken', row.broken, AppTheme.loss),
          ],
        ),
      ],
    ),
  );
}

class _HeroPill extends StatelessWidget {
  const _HeroPill(this.text, this.positive);

  final String text;
  final bool positive;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: positive ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5),
        fontWeight: FontWeight.w800,
      ),
    ),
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

    Widget cell(
      int flex,
      Widget child, {
      Alignment align = Alignment.centerRight,
    }) => Expanded(
      flex: flex,
      child: Align(alignment: align, child: child),
    );

    if (rows.isEmpty) return const Text('Nothing to show yet.');
    return Column(
      children: [
        Row(
          children: [
            cell(4, Text('Name', style: head), align: Alignment.centerLeft),
            cell(2, Text('Trades', style: head)),
            cell(2, Text('Win %', style: head)),
            cell(3, Text('Net', style: head)),
            cell(2, Text('Avg R', style: head)),
          ],
        ),
        const Divider(height: 14),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                cell(
                  4,
                  Text(
                    r.name,
                    style: body.copyWith(fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis,
                  ),
                  align: Alignment.centerLeft,
                ),
                cell(2, Text('${r.count}', style: AppTheme.numeric(body))),
                cell(
                  2,
                  Text(
                    '${r.winRate.toStringAsFixed(0)}%',
                    style: AppTheme.numeric(body),
                  ),
                ),
                cell(
                  3,
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatMoney(r.net, currency),
                      style: AppTheme.numeric(
                        body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: r.net == 0
                              ? null
                              : (r.net > 0 ? AppTheme.profit : AppTheme.loss),
                        ),
                      ),
                    ),
                  ),
                ),
                cell(
                  2,
                  Text(
                    r.avgR == null ? '—' : '${r.avgR!.toStringAsFixed(1)}R',
                    style: AppTheme.numeric(body),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
