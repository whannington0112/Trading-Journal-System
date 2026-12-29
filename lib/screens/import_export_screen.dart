import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/trade_store.dart';
import '../data/workspace.dart';
import '../theme/app_theme.dart';
import '../utils/file_io.dart';
import '../utils/formatters.dart';
import '../utils/trade_export.dart';
import '../utils/trade_import.dart';
import '../widgets/app_card.dart';

class ImportExportScreen extends StatefulWidget {
  const ImportExportScreen({super.key});

  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  PickedText? _file;
  ImportResult? _result;
  bool _dayFirst = true;
  bool? _profitNet;
  bool _busy = false;

  TradeStore get _store => Workspace.current!.trades;

  void _say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Set<String> get _known => {
        for (final t in _store.trades) ...[t.id, if (t.externalId != null) t.externalId!],
      };

  void _parse() {
    final f = _file;
    if (f == null) return;
    setState(() {
      _result = parseTradesCsv(
        f.text,
        accountCurrency: _store.currency,
        knownIds: _known,
        dayFirst: _dayFirst,
        profitIsNet: _profitNet,
      );
    });
  }

  Future<void> _pick() async {
    try {
      final f = await pickCsvFile();
      if (f == null) return;
      _file = f;
      _profitNet = null;
      _parse();
    } catch (_) {
      if (mounted) _say('Could not read that file.');
    }
  }

  Future<void> _import() async {
    final r = _result;
    if (r == null || r.trades.isEmpty) return;
    setState(() => _busy = true);
    final err = await _store.importMany(r.trades);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) return _say(err);
    final n = r.trades.length;
    setState(() {
      _file = null;
      _result = null;
    });
    _say('Imported $n trade${n == 1 ? '' : 's'}.');
  }

  Future<void> _export() async {
    if (_store.trades.isEmpty) return _say('There are no trades to export yet.');
    try {
      final ok = await saveTextFile(
        fileName: 'trade-journal-${formatDate(DateTime.now())}.csv',
        text: tradesToCsv(_store.trades),
      );
      if (mounted && ok) _say('Saved.');
    } catch (_) {
      if (mounted) _say('Could not save a file here. Use Copy instead.');
    }
  }

  Future<void> _copy() async {
    if (_store.trades.isEmpty) return _say('There are no trades to export yet.');
    await Clipboard.setData(ClipboardData(text: tradesToCsv(_store.trades)));
    if (mounted) _say('Copied. Paste it into a spreadsheet.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final r = _result;

    return Scaffold(
      appBar: AppBar(title: const Text('Import & export')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              AppCard(
                title: 'Import trades',
                subtitle: 'Closed trades from a broker or MetaTrader CSV',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'It looks for columns such as Symbol, Type, Volume, Open Time, '
                      'Close Time, Open Price, Close Price, S/L, T/P, Commission, Swap '
                      'and Profit. MetaTrader exports reports as HTML or Excel: open '
                      'the report in a spreadsheet and save it as CSV first. Trades '
                      'already in your journal are skipped, so importing twice is safe.',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _busy ? null : _pick,
                      icon: const Icon(Icons.upload_file),
                      label: Text(_file == null ? 'Choose CSV file' : 'Choose a different file'),
                    ),
                    if (_file != null) ...[
                      const SizedBox(height: 8),
                      Text(_file!.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                    if (r != null && !r.usable) ...[
                      const SizedBox(height: 12),
                      Text(
                        'This file is missing: ${r.missingColumns.join(', ')}. '
                        'Check the column names in the first row.',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    if (r != null && r.usable) ...[
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Dates are day first (31/12/2026)'),
                        subtitle: const Text('Turn off for month first (12/31/2026)'),
                        value: _dayFirst,
                        onChanged: (v) {
                          _dayFirst = v;
                          _parse();
                        },
                      ),
                      if (r.hasCostColumns)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Profit already includes commission and swap'),
                          subtitle: const Text('MetaTrader reports do not, so this is off for them'),
                          value: _profitNet ?? r.profitIsNet,
                          onChanged: (v) {
                            _profitNet = v;
                            _parse();
                          },
                        ),
                      const Divider(height: 24),
                      _line('Ready to import', '${r.trades.length}', AppTheme.profit),
                      _line('Already in your journal', '${r.duplicates}', null),
                      _line('Skipped (open positions, deposits)', '${r.skipped}', null),
                      _line('Problems', '${r.issues.length}',
                          r.issues.isEmpty ? null : theme.colorScheme.error),
                      if (r.trades.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text('Preview', style: theme.textTheme.labelLarge),
                        for (final t in r.trades.take(5))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${t.symbol} ${t.direction.name} ${formatNumber(t.lotSize, maxDecimals: 3)} lots',
                            ),
                            subtitle: Text(formatDateTime(t.openedAt)),
                            trailing: Text(
                              formatMoney(t.profit ?? 0, _store.currency),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: (t.profit ?? 0) >= 0 ? AppTheme.profit : AppTheme.loss,
                              ),
                            ),
                          ),
                      ],
                      if (r.issues.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text('Problems', style: theme.textTheme.labelLarge),
                        for (final i in r.issues.take(15))
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('Row ${i.line}: ${i.message}', style: theme.textTheme.bodySmall),
                          ),
                        if (r.issues.length > 15)
                          Text('and ${r.issues.length - 15} more', style: theme.textTheme.bodySmall),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: (_busy || r.trades.isEmpty) ? null : _import,
                        child: _busy
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5),
                              )
                            : Text('Import ${r.trades.length} trade${r.trades.length == 1 ? '' : 's'}'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'R-multiples use the stop loss in the report. If you moved your '
                        'stop after entering, that is the final stop, not the first.',
                        style: theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                title: 'Export your journal',
                subtitle: 'All trades for this account as a CSV you can open in Excel or Sheets',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _export,
                      icon: const Icon(Icons.download),
                      label: const Text('Save CSV'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _copy,
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String k, String v, Color? c) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(child: Text(k)),
            Text(v, style: TextStyle(fontWeight: FontWeight.w700, color: c)),
          ],
        ),
      );
}