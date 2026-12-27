import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_card.dart';

class WorldClock extends StatefulWidget {
  const WorldClock({super.key});

  @override
  State<WorldClock> createState() => _WorldClockState();
}

class _WorldClockState extends State<WorldClock> {
  late Timer _timer;
  DateTime _now = DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now().toUtc());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:'
      '${d.minute.toString().padLeft(2, '0')}:'
      '${d.second.toString().padLeft(2, '0')} UTC';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sessions = [
      _Session('Sydney', 22, 7),
      _Session('Tokyo', 0, 9),
      _Session('London', 7, 16),
      _Session('New York', 13, 22),
    ];

    return AppCard(
      title: 'World market clock',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF16A34A),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'LIVE',
            style: theme.textTheme.labelSmall?.copyWith(
              color: const Color(0xFF16A34A),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _time(_now),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Indicative sessions based on UTC',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          for (final session in sessions)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(
                    session.isOpen(_now) ? Icons.circle : Icons.circle_outlined,
                    size: 14,
                    color: session.isOpen(_now)
                        ? const Color(0xFF16A34A)
                        : theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(session.name)),
                  Text(
                    session.isOpen(_now) ? 'Open' : 'Closed',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: session.isOpen(_now)
                          ? const Color(0xFF16A34A)
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Session {
  const _Session(this.name, this.openHour, this.closeHour);

  final String name;
  final int openHour;
  final int closeHour;

  bool isOpen(DateTime now) {
    final hour = now.hour;
    if (openHour < closeHour) return hour >= openHour && hour < closeHour;
    return hour >= openHour || hour < closeHour;
  }
}
