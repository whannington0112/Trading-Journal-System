/// Rounds [value] DOWN to a multiple of [step] (never above the budget).
double floorToStep(double value, double step) {
  if (step <= 0) return value;
  final steps = (value / step + 1e-9).floor();
  return double.parse((steps * step).toStringAsFixed(8));
}

/// Money lost per 1.00 lot if the stop is hit. The spread widens the real
/// distance when your entry price comes from the chart, and commission is a
/// round-turn cost per lot.
double lossPerLot({
  required double stopPips,
  required double pipValue,
  double spreadPips = 0,
  double commissionPerLot = 0,
}) =>
    (stopPips + spreadPips) * pipValue + commissionPerLot;

/// Net money made per 1.00 lot if the target is hit (can be <= 0 when the
/// target is closer than your trading costs).
double rewardPerLot({
  required double targetPips,
  required double pipValue,
  double spreadPips = 0,
  double commissionPerLot = 0,
}) =>
    (targetPips - spreadPips) * pipValue - commissionPerLot;

class PositionPlan {
  const PositionPlan({
    required this.lots,
    required this.lossPerLot,
    required this.riskAtStop,
    required this.pipValue,
    required this.spreadCost,
    required this.commissionCost,
    required this.minLotRisk,
    this.riskBudget,
    this.rewardAtTarget,
    this.riskReward,
    this.belowMinLot = false,
    this.cappedAtMax = false,
  });

  final double lots;
  final double lossPerLot;
  final double riskAtStop; // what you actually lose if stopped out
  final double pipValue;
  final double spreadCost;
  final double commissionCost;
  final double minLotRisk; // risk of the smallest allowed lot
  final double? riskBudget;
  final double? rewardAtTarget; // net of costs
  final double? riskReward; // net reward / risk
  final bool belowMinLot;
  final bool cappedAtMax;
}

PositionPlan _build({
  required double lots,
  required double stopPips,
  required double pipValue,
  required double spreadPips,
  required double commissionPerLot,
  required double minLot,
  double? targetPips,
  double? riskBudget,
  bool belowMin = false,
  bool capped = false,
}) {
  final lpl = lossPerLot(
    stopPips: stopPips,
    pipValue: pipValue,
    spreadPips: spreadPips,
    commissionPerLot: commissionPerLot,
  );
  double? rpl;
  if (targetPips != null && targetPips > 0) {
    rpl = rewardPerLot(
      targetPips: targetPips,
      pipValue: pipValue,
      spreadPips: spreadPips,
      commissionPerLot: commissionPerLot,
    );
  }
  return PositionPlan(
    lots: lots,
    lossPerLot: lpl,
    riskAtStop: lots * lpl,
    pipValue: pipValue,
    spreadCost: lots * spreadPips * pipValue,
    commissionCost: lots * commissionPerLot,
    minLotRisk: minLot * lpl,
    riskBudget: riskBudget,
    rewardAtTarget: rpl == null ? null : lots * rpl,
    riskReward: rpl == null ? null : rpl / lpl,
    belowMinLot: belowMin,
    cappedAtMax: capped,
  );
}

/// "How many lots can I trade for this much risk?"
/// Rounds down to the broker's [lotStep], so the real risk never exceeds
/// [riskAmount]. Returns null for unusable input.
PositionPlan? planPosition({
  required double riskAmount,
  required double stopPips,
  required double pipValue,
  double? targetPips,
  double spreadPips = 0,
  double commissionPerLot = 0,
  double lotStep = 0.01,
  double minLot = 0.01,
  double? maxLot,
}) {
  if (riskAmount <= 0 || stopPips <= 0 || pipValue <= 0 || lotStep <= 0) {
    return null;
  }
  final perLot = lossPerLot(
    stopPips: stopPips,
    pipValue: pipValue,
    spreadPips: spreadPips,
    commissionPerLot: commissionPerLot,
  );
  var lots = floorToStep(riskAmount / perLot, lotStep);
  var capped = false;
  if (maxLot != null && lots > maxLot) {
    lots = floorToStep(maxLot, lotStep);
    capped = true;
  }
  final belowMin = lots < minLot - 1e-9;
  if (belowMin) lots = 0;
  return _build(
    lots: lots,
    stopPips: stopPips,
    pipValue: pipValue,
    spreadPips: spreadPips,
    commissionPerLot: commissionPerLot,
    minLot: minLot,
    targetPips: targetPips,
    riskBudget: riskAmount,
    belowMin: belowMin,
    capped: capped,
  );
}

/// "I plan to trade this many lots. What am I risking?"
PositionPlan? riskForLots({
  required double lots,
  required double stopPips,
  required double pipValue,
  double? targetPips,
  double spreadPips = 0,
  double commissionPerLot = 0,
  double minLot = 0.01,
}) {
  if (lots <= 0 || stopPips <= 0 || pipValue <= 0) return null;
  return _build(
    lots: lots,
    stopPips: stopPips,
    pipValue: pipValue,
    spreadPips: spreadPips,
    commissionPerLot: commissionPerLot,
    minLot: minLot,
    targetPips: targetPips,
  );
}