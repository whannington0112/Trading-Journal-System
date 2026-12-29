import 'package:material_ui/material_ui.dart';

import '../widgets/page_scaffold.dart';
import 'calculators/compounding_tab.dart';
import 'calculators/position_size_tab.dart';

class CalculatorsScreen extends StatelessWidget {
  const CalculatorsScreen({super.key, this.currency = 'USD', this.balance});

  final String currency;
  final double? balance;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: PageScaffold(
        title: 'Calculators',
        subtitle: 'Size your risk and plan your growth',
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Position size & risk'),
            Tab(text: 'Compounding'),
          ],
        ),
        body: TabBarView(
          children: [
            PositionSizeTab(currency: currency, balance: balance),
            CompoundingTab(currency: currency, balance: balance),
          ],
        ),
      ),
    );
  }
}