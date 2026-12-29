import 'package:material_ui/material_ui.dart';

import '../data/workspace.dart';
import '../widgets/app_card.dart';
import 'import_export_screen.dart';
import 'instruments_screen.dart';
import 'playbook_screen.dart';
import 'reviews_screen.dart';
import 'risk_limits_screen.dart';

class ToolsCard extends StatelessWidget {
  const ToolsCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (Workspace.current == null) return const SizedBox.shrink();

    Widget tile(IconData icon, String title, String subtitle, Widget screen) =>
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => screen)),
        );

    return AppCard(
      title: 'Journal tools',
      child: Column(
        children: [
          tile(
            Icons.checklist,
            'Playbook',
            'Your rules and common mistakes',
            const PlaybookScreen(),
          ),
          tile(
            Icons.shield_outlined,
            'Risk limits',
            'Daily loss, trades per day and more',
            const RiskLimitsScreen(),
          ),
          tile(
            Icons.rate_review_outlined,
            'Reviews',
            'Daily and weekly reflections',
            const ReviewsScreen(),
          ),
          tile(
            Icons.tune,
            'Instruments',
            'Your broker\'s exact contract specs',
            const InstrumentsScreen(),
          ),
          tile(
            Icons.swap_vert,
            'Import & export',
            'Bring in broker history or take your data out',
            const ImportExportScreen(),
          ),
        ],
      ),
    );
  }
}
