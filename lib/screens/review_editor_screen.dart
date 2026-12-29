import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../data/workspace.dart';
import '../models/review.dart';
import '../utils/analytics.dart';
import '../utils/formatters.dart';
import '../widgets/app_card.dart';
import '../widgets/stat_card.dart';

const _moods = ['Rough', 'Meh', 'Okay', 'Good', 'Great'];

class ReviewEditorScreen extends StatefulWidget {
  const ReviewEditorScreen({super.key, required this.period, required this.start});

  final ReviewPeriod period;
  final DateTime start;

  @override
  State<ReviewEditorScreen> createState() => _ReviewEditorScreenState();
}

class _ReviewEditorScreenState extends State<ReviewEditorScreen> {
  late final TextEditingController _well;
  late final TextEditingController _improve;
  late final TextEditingController _plan;
  late int _mood;
  Review? _existing;
  bool _busy = false;

  bool get _daily => widget.period == ReviewPeriod.day;

  @override
  void initState() {
    super.initState();
    _existing = Workspace.current!.reviews.find(widget.period, widget.start);
    _well = TextEditingController(text: _existing?.wentWell ?? '');
    _improve = TextEditingController(text: _existing?.toImprove ?? '');
    _plan = TextEditingController(text: _existing?.nextPlan ?? '');
    _mood = _existing?.mood ?? 0;
  }

  @override
  void dispose() {
    _well.dispose();
    _improve.dispose();
    _plan.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final r = Review(
      id: _existing?.id ?? const Uuid().v4(),
      period: widget.period,
      periodStart: widget.start,
      wentWell: _well.text.trim(),
      toImprove: _improve.text.trim(),
      nextPlan: _plan.text.trim(),
      mood: _mood,
    );
    final err = await Workspace.current!.reviews.save(r);
    if (!mounted) return;
    if (err != null) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final existing = _existing;
    if (existing == null) return;
    final err = await Workspace.current!.reviews.delete(existing.id);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final w = Workspace.current!;
    final theme = Theme.of(context);
    final end = Review.endOf(widget.period, widget.start);
    final inPeriod = [
      for (final t in w.trades.trades)
        if (t.isClosed && !t.date.isBefore(widget.start) && t.date.isBefore(end)) t,
    ];
    final a = Analytics.from(inPeriod, startingBalance: 0);
    final cur = w.trades.currency;
    final title = _daily
        ? formatDayLabel(widget.start)
        : 'Week of ${formatDayLabel(widget.start)}';
    const gap = SizedBox(height: 16);

    Widget field(String label, String hint, TextEditingController c) => TextField(
          controller: c,
          minLines: 3,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            alignLabelWithHint: true,
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (_existing != null)
            IconButton(
              tooltip: 'Delete review',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (a.count == 0)
                Text('No closed trades in this period.', style: theme.textTheme.bodyMedium)
              else
                GridView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 104,
                  ),
                  children: [
                    StatCard(label: 'Net result', value: formatMoney(a.netProfit, cur)),
                    StatCard(label: 'Trades', value: '${a.count}', caption: '${a.winRate.toStringAsFixed(0)}% won'),
                    StatCard(
                      label: 'Average R',
                      value: a.avgR == null ? '—' : '${a.avgR!.toStringAsFixed(2)}R',
                    ),
                    StatCard(
                      label: 'Discipline',
                      value: a.discipline == null ? '—' : '${a.discipline!.toStringAsFixed(0)}/100',
                    ),
                  ],
                ),
              gap,
              AppCard(
                title: 'How did it feel?',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (var i = 0; i < _moods.length; i++)
                      ChoiceChip(
                        label: Text(_moods[i]),
                        selected: _mood == i + 1,
                        onSelected: (s) => setState(() => _mood = s ? i + 1 : 0),
                      ),
                  ],
                ),
              ),
              gap,
              field(
                _daily ? 'What went well today?' : 'What went well this week?',
                'Trades or habits you want to repeat',
                _well,
              ),
              gap,
              field(
                'What would you do differently?',
                'Mistakes, rushed entries, rules you broke',
                _improve,
              ),
              gap,
              field(
                _daily ? 'Plan for tomorrow' : 'Plan for next week',
                'Setups to look for, levels, limits',
                _plan,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Save review'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}