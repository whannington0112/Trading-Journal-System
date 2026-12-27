import 'package:material_ui/material_ui.dart';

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
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Calculators'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Position size & risk'),
              Tab(text: 'Compounding'),
            ],
          ),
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