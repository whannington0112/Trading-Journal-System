import 'package:material_ui/material_ui.dart';

import '../data/trade_store.dart';
import '../data/media_service.dart';
import '../models/trade.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/guardrail_banner.dart';
import '../widgets/open_trade_card.dart';
import '../widgets/trade_tile.dart';
import 'add_trade_screen.dart';
import 'close_trade_sheet.dart';
import '../widgets/page_scaffold.dart';

enum _Filter { all, open, wins, losses }

class _Header {
  const _Header(this.title, this.count, {this.net});
  final String title;
  final int count;
  final double? net;
}

class TradesScreen extends StatefulWidget {
  const TradesScreen({super.key, required this.store});

  final TradeStore store;

  @override
  State<TradesScreen> createState() => _TradesScreenState();
}

class _TradesScreenState extends State<TradesScreen> {
  _Filter _filter = _Filter.all;
  String _query = '';

  TradeStore get store => widget.store;

  bool _matches(Trade t) {
    final ok = switch (_filter) {
      _Filter.all => true,
      _Filter.open => !t.isClosed,
      _Filter.wins => t.isClosed && (t.profit ?? 0) > 0,
      _Filter.losses => t.isClosed && (t.profit ?? 0) < 0,
    };
    if (!ok) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return t.symbol.toLowerCase().contains(q) ||
        t.strategy.toLowerCase().contains(q) ||
        t.notes.toLowerCase().contains(q) ||
        t.tags.any((x) => x.contains(q));
  }

  Future<void> _openForm(BuildContext context, {Trade? existing}) async {
    final trade = await Navigator.of(context).push<Trade>(
      MaterialPageRoute(
        builder: (_) => AddTradeScreen(
          existing: existing,
          currency: store.currency,
          balance: store.currentBalance,
          strategies: store.strategies,
        ),
      ),
    );
    if (trade == null) return;
    final error = await store.upsert(trade);
    if (error != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _close(
    BuildContext context,
    Trade t,
    CloseOutcome outcome,
  ) async {
    final closed = await showCloseTradeSheet(
      context,
      trade: t,
      outcome: outcome,
      currency: store.currency,
    );
    if (closed == null) return;
    final error = await store.upsert(closed);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? '${t.symbol} closed')));
  }

  List<Object> _items(List<Trade> open, List<Trade> closed) {
    final items = <Object>[];
    if (open.isNotEmpty) {
      items
        ..add(_Header('Open positions', open.length))
        ..addAll(open);
    }
    DateTime dayOf(Trade t) => DateTime(t.date.year, t.date.month, t.date.day);
    final totals = <DateTime, (double, int)>{};
    for (final t in closed) {
      final d = dayOf(t);
      final c = totals[d] ?? (0.0, 0);
      totals[d] = (c.$1 + (t.profit ?? 0), c.$2 + 1);
    }
    DateTime? last;
    for (final t in closed) {
      final d = dayOf(t);
      if (last != d) {
        final tot = totals[d]!;
        items.add(_Header(formatDayLabel(d), tot.$2, net: tot.$1));
        last = d;
      }
      items.add(t);
    }
    return items;
  }

  Widget _headerRow(BuildContext context, _Header h) {
    final theme = Theme.of(context);
    final net = h.net;
    final color = net == null || net == 0
        ? theme.colorScheme.onSurfaceVariant
        : (net > 0 ? AppTheme.profit : AppTheme.loss);
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(h.title, style: theme.textTheme.titleSmall)),
          Text(
            '${h.count} trade${h.count == 1 ? '' : 's'}${net == null ? '' : ' · '}',
            style: theme.textTheme.bodySmall,
          ),
          if (net != null)
            Text(
              formatMoney(net, store.currency),
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }

  Widget _tradeRow(BuildContext context, Trade t) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Dismissible(
        key: ValueKey(t.id),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(Icons.delete, color: scheme.onErrorContainer),
        ),
        onDismissed: (_) async {
          final messenger = ScaffoldMessenger.of(context);
          final error = await store.remove(t.id);
          final bar = messenger.showSnackBar(
            SnackBar(
              content: Text(error ?? '${t.symbol} trade deleted'),
              action: error != null
                  ? null
                  : SnackBarAction(
                      label: 'Undo',
                      onPressed: () => store.upsert(t),
                    ),
            ),
          );
          bar.closed.then((reason) {
            if (error == null && reason != SnackBarClosedReason.action) {
              for (final p in [t.entryImage, t.exitImage]) {
                if (p != null) MediaService.instance.remove(p);
              }
            }
          });
        },
        child: t.isClosed
            ? TradeTile(
                trade: t,
                currency: store.currency,
                onTap: () => _openForm(context, existing: t),
              )
            : OpenTradeCard(
                trade: t,
                currency: store.currency,
                onTap: () => _openForm(context, existing: t),
                onClose: (o) => _close(context, t, o),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: 'Journal',
      subtitle: 'Every trade, open and closed',
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (store.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (store.error != null) {
            return ErrorState(message: store.error!, onRetry: store.load);
          }
          if (store.trades.isEmpty) {
            return EmptyState(
              icon: Icons.menu_book,
              title: 'No trades yet',
              message:
                  'Log a trade when you enter it. When it ends, come back '
                  'and close it with one tap.',
              actionLabel: 'Add trade',
              onAction: () => _openForm(context),
            );
          }
          final openCount = store.trades.where((t) => !t.isClosed).length;
          final filtered = store.trades.where(_matches).toList();
          final open = filtered.where((t) => !t.isClosed).toList()
            ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
          final closed = filtered.where((t) => t.isClosed).toList();
          final items = _items(open, closed);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: GuardrailBanner(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Column(
                      children: [
                        TextField(
                          decoration: const InputDecoration(
                            hintText: 'Search symbol, strategy, tag or note',
                            prefixIcon: Icon(Icons.search),
                          ),
                          onChanged: (v) => setState(() => _query = v),
                        ),
                        const SizedBox(height: 8),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final f in _Filter.values) ...[
                                ChoiceChip(
                                  label: Text(switch (f) {
                                    _Filter.all => 'All',
                                    _Filter.open => 'Open ($openCount)',
                                    _Filter.wins => 'Wins',
                                    _Filter.losses => 'Losses',
                                  }),
                                  selected: _filter == f,
                                  onSelected: (_) =>
                                      setState(() => _filter = f),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('No matching trades.'))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                            itemCount: items.length,
                            itemBuilder: (context, i) {
                              final item = items[i];
                              if (item is _Header) {
                                return _headerRow(context, item);
                              }
                              return _tradeRow(context, item as Trade);
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'journal-add-trade',
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add trade'),
      ),
    );
  }
}
