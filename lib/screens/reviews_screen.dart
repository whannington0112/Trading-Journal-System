import 'package:material_ui/material_ui.dart';

import '../data/workspace.dart';
import '../models/review.dart';
import '../models/trade.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'review_editor_screen.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  ReviewPeriod _period = ReviewPeriod.week;

  String _label(ReviewPeriod p, DateTime start) {
    final today = Review.dayStart(DateTime.now());
    if (p == ReviewPeriod.day) {
      final diff = today.difference(start).inDays;
      if (diff == 0) return 'Today';
      if (diff == 1) return 'Yesterday';
      return formatDayLabel(start);
    }
    final thisWeek = Review.weekStart(today);
    if (start == thisWeek) return 'This week';
    if (start == DateTime(thisWeek.year, thisWeek.month, thisWeek.day - 7)) return 'Last week';
    final end = DateTime(start.year, start.month, start.day + 6);
    return '${start.day} ${monthNames[start.month - 1].substring(0, 3)} to '
        '${end.day} ${monthNames[end.month - 1].substring(0, 3)}';
  }

  @override
  Widget build(BuildContext context) {
    final w = Workspace.current!;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: const Text('Reviews')),
      body: ListenableBuilder(
        listenable: Listenable.merge([w.reviews, w.trades]),
        builder: (context, _) {
          final today = Review.dayStart(DateTime.now());
          final starts = _period == ReviewPeriod.week
              ? [for (var i = 0; i < 12; i++) DateTime(Review.weekStart(today).year, Review.weekStart(today).month, Review.weekStart(today).day - 7 * i)]
              : [for (var i = 0; i < 14; i++) DateTime(today.year, today.month, today.day - i)];
          final closed = w.trades.trades.where((t) => t.isClosed).toList();

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  SegmentedButton<ReviewPeriod>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: ReviewPeriod.week, label: Text('Weekly')),
                      ButtonSegment(value: ReviewPeriod.day, label: Text('Daily')),
                    ],
                    selected: {_period},
                    onSelectionChanged: (s) => setState(() => _period = s.first),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A short reflection turns a list of trades into lessons. '
                    'Reviewing weekly is enough for most traders.',
                    style: theme.textTheme.bodySmall?.copyWith(color: muted),
                  ),
                  const SizedBox(height: 12),
                  for (final start in starts)
                    Builder(builder: (context) {
                      final end = Review.endOf(_period, start);
                      final inPeriod = [
                        for (final Trade t in closed)
                          if (!t.date.isBefore(start) && t.date.isBefore(end)) t,
                      ];
                      final net = inPeriod.fold<double>(0, (s, t) => s + (t.profit ?? 0));
                      final done = w.reviews.find(_period, start);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ReviewEditorScreen(period: _period, start: start),
                              ),
                            ),
                            title: Text(
                              _label(_period, start),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: inPeriod.isEmpty
                                ? const Text('No closed trades')
                                : Text(
                                    '${inPeriod.length} trade${inPeriod.length == 1 ? '' : 's'}, '
                                    '${formatMoney(net, w.trades.currency)}',
                                    style: TextStyle(
                                      color: net == 0 ? null : (net > 0 ? AppTheme.profit : AppTheme.loss),
                                    ),
                                  ),
                            trailing: done != null
                                ? const Chip(
                                    avatar: Icon(Icons.check_circle, size: 18),
                                    label: Text('Reviewed'),
                                  )
                                : const Icon(Icons.chevron_right),
                          ),
                        ),
                      );
                    }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}