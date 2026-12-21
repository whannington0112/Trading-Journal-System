import 'package:material_ui/material_ui.dart';

import 'screens/trades_screen.dart';
import 'theme/app_theme.dart';

void main() => runApp(const TradeJournalApp());

class TradeJournalApp extends StatelessWidget {
  const TradeJournalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Trade Journal',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const TradesScreen(),
    );
  }
}