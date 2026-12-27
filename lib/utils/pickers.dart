import 'package:material_ui/material_ui.dart';

Future<DateTime?> pickDateTime(
  BuildContext context,
  DateTime initial, {
  DateTime? first,
  DateTime? last,
}) async {
  final lastDate = last ?? DateTime.now().add(const Duration(days: 1));
  final d = await showDatePicker(
    context: context,
    initialDate: initial.isAfter(lastDate) ? lastDate : initial,
    firstDate: first ?? DateTime(2000),
    lastDate: lastDate,
  );
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  return DateTime(d.year, d.month, d.day, t?.hour ?? initial.hour, t?.minute ?? initial.minute);
}