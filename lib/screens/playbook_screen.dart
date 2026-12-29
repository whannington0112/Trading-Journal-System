import 'package:material_ui/material_ui.dart';

import '../data/workspace.dart';
import '../models/playbook_item.dart';
import '../models/trade.dart';
import '../widgets/app_card.dart';

const suggestedRules = [
  'Traded in the direction of the higher-timeframe trend',
  'Waited for my confirmation signal',
  'Entry matched my written setup',
  'Stop loss placed before entering',
  'Risk was within my per-trade limit',
  'No trade just before high-impact news',
];

class PlaybookScreen extends StatelessWidget {
  const PlaybookScreen({super.key});

  void _say(BuildContext context, String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<String?> _ask(BuildContext context, String title, {String initial = ''}) async {
    final c = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
        ],
      ),
    );
    final t = result?.trim() ?? '';
    return t.isEmpty ? null : t;
  }

  Future<void> _add(BuildContext context, PlaybookStore pb, PlaybookKind kind) async {
    final label = await _ask(context, kind == PlaybookKind.rule ? 'New rule' : 'New mistake');
    if (label == null) return;
    final err = await pb.add(kind, label);
    if (err != null && context.mounted) _say(context, err);
  }

  Future<void> _edit(BuildContext context, PlaybookStore pb, PlaybookItem i) async {
    final label = await _ask(context, 'Edit', initial: i.label);
    if (label == null) return;
    final err = await pb.rename(i, label);
    if (err != null && context.mounted) _say(context, err);
  }

  Future<void> _remove(BuildContext context, PlaybookStore pb, PlaybookItem i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this item?'),
        content: const Text('It disappears from new trades. Past trades keep their history.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await pb.archive(i);
    if (err != null && context.mounted) _say(context, err);
  }

  Widget _list(BuildContext context, PlaybookStore pb, List<PlaybookItem> items) {
    return Column(
      children: [
        for (final i in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(i.label),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(context, pb, i),
                ),
                IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _remove(context, pb, i),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pb = Workspace.current!.playbook;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Playbook')),
      body: ListenableBuilder(
        listenable: pb,
        builder: (context, _) {
          if (pb.loading) return const Center(child: CircularProgressIndicator());
          final rules = pb.rules;
          final mistakes = pb.mistakes;
          final unused = suggestedRules.where((s) => !rules.any((r) => r.label == s)).toList();

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  AppCard(
                    title: 'Pre-trade rules',
                    subtitle: 'You tick these on every trade. The dashboard then shows '
                        'what happens when you follow or break each one.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (rules.isEmpty)
                          Text(
                            'No rules yet. Until you add some, trades use a simple '
                            '"I followed my plan" switch.',
                            style: theme.textTheme.bodySmall,
                          )
                        else
                          _list(context, pb, rules),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _add(context, pb, PlaybookKind.rule),
                          icon: const Icon(Icons.add),
                          label: const Text('Add a rule'),
                        ),
                        if (unused.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text('Ideas', style: theme.textTheme.labelLarge),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (final s in unused)
                                ActionChip(
                                  label: Text(s),
                                  onPressed: () async {
                                    final err = await pb.add(PlaybookKind.rule, s);
                                    if (err != null && context.mounted) _say(context, err);
                                  },
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    title: 'Common mistakes',
                    subtitle: 'Tag these on a trade to see what each one costs you.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (mistakes.isEmpty) ...[
                          Text(
                            'You are using the built-in list: ${tradeMistakes.join(', ')}.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final err = await pb.addAll(PlaybookKind.mistake, tradeMistakes);
                              if (err != null && context.mounted) _say(context, err);
                            },
                            icon: const Icon(Icons.copy_all),
                            label: const Text('Copy the starter list so I can edit it'),
                          ),
                        ] else
                          _list(context, pb, mistakes),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _add(context, pb, PlaybookKind.mistake),
                          icon: const Icon(Icons.add),
                          label: const Text('Add a mistake'),
                        ),
                      ],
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
}