class RiskLimits {
  const RiskLimits({
    this.maxRiskPct,
    this.dailyLossPct,
    this.maxTradesPerDay,
    this.maxDrawdownPct,
  });

  factory RiskLimits.fromRow(Map<String, dynamic> r) {
    double? d(Object? v) =>
        v == null ? null : (v is num ? v.toDouble() : double.parse(v.toString()));
    return RiskLimits(
      maxRiskPct: d(r['max_risk_pct']),
      dailyLossPct: d(r['daily_loss_pct']),
      maxTradesPerDay: (r['max_trades_per_day'] as num?)?.toInt(),
      maxDrawdownPct: d(r['max_drawdown_pct']),
    );
  }

  final double? maxRiskPct;
  final double? dailyLossPct;
  final int? maxTradesPerDay;
  final double? maxDrawdownPct;

  bool get isEmpty =>
      maxRiskPct == null &&
      dailyLossPct == null &&
      maxTradesPerDay == null &&
      maxDrawdownPct == null;

  Map<String, dynamic> toRow(String accountId) => {
        'account_id': accountId,
        'max_risk_pct': maxRiskPct,
        'daily_loss_pct': dailyLossPct,
        'max_trades_per_day': maxTradesPerDay,
        'max_drawdown_pct': maxDrawdownPct,
      };
}