import 'package:material_ui/material_ui.dart';

import '../models/instrument.dart';

/// Type a symbol or a name (EURUSD, gold, us30, oil, yield) and pick from the
/// list. Aliases such as GOLD, NAS100 and WTI resolve to the right instrument.
class InstrumentPicker extends StatefulWidget {
  const InstrumentPicker({
    super.key,
    this.controller,
    this.validator,
    this.onSelected,
    this.onChanged,
    this.showPopular = true,
    this.label = 'Symbol',
  });

  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final ValueChanged<Instrument>? onSelected;

  /// Fires when the text starts or stops matching a known instrument.
  final ValueChanged<Instrument?>? onChanged;
  final bool showPopular;
  final String label;

  @override
  State<InstrumentPicker> createState() => _InstrumentPickerState();
}

class _InstrumentPickerState extends State<InstrumentPicker> {
  late final TextEditingController _controller =
      widget.controller ?? TextEditingController();
  final FocusNode _focus = FocusNode();
  String? _last;

  @override
  void initState() {
    super.initState();
    _last = Instrument.bySymbol(_controller.text)?.symbol;
    _controller.addListener(_changed);
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    if (widget.controller == null) _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    final s = Instrument.bySymbol(_controller.text)?.symbol;
    if (s != _last) {
      _last = s;
      widget.onChanged?.call(s == null ? null : Instrument.bySymbol(s));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showPopular) ...[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final i in Instrument.popular)
                ActionChip(
                  label: Text(i.symbol),
                  onPressed: () {
                    _controller.text = i.symbol;
                    widget.onSelected?.call(i);
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        LayoutBuilder(
          builder: (context, c) => RawAutocomplete<Instrument>(
            textEditingController: _controller,
            focusNode: _focus,
            displayStringForOption: (i) => i.symbol,
            optionsBuilder: (v) => Instrument.search(v.text),
            onSelected: (i) => widget.onSelected?.call(i),
            fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
                TextFormField(
              controller: controller,
              focusNode: focusNode,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: widget.label,
                hintText: 'Type EURUSD, GOLD, US30, USOIL, US10Y...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: const Icon(Icons.arrow_drop_down),
              ),
              validator: widget.validator,
              onFieldSubmitted: (_) => onSubmitted(),
            ),
            optionsViewBuilder: (context, onSelected, options) => Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  width: c.maxWidth,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (context, i) {
                        final o = options.elementAt(i);
                        return ListTile(
                          dense: true,
                          title: Text(
                            o.symbol,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${o.name} · ${o.assetClass.label}',
                            style: theme.textTheme.bodySmall,
                          ),
                          onTap: () => onSelected(o),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}