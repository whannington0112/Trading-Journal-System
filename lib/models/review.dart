import '../utils/formatters.dart';

enum ReviewPeriod { day, week }

class Review {
  const Review({
    required this.id,
    required this.period,
    required this.periodStart,
    this.wentWell = '',
    this.toImprove = '',
    this.nextPlan = '',
    this.mood = 0,
  });

  factory Review.fromRow(Map<String, dynamic> r) => Review(
        id: r['id'] as String,
        period: ReviewPeriod.values.byName(r['period'] as String),
        periodStart: DateTime.parse(r['period_start'] as String),
        wentWell: (r['went_well'] as String?) ?? '',
        toImprove: (r['to_improve'] as String?) ?? '',
        nextPlan: (r['next_plan'] as String?) ?? '',
        mood: (r['mood'] as num?)?.toInt() ?? 0,
      );

  final String id;
  final ReviewPeriod period;
  final DateTime periodStart;
  final String wentWell;
  final String toImprove;
  final String nextPlan;
  final int mood; // 0 = not set, 1 to 5

  static DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);
  static DateTime weekStart(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - 1)); // Monday

  /// First instant after the period.
  static DateTime endOf(ReviewPeriod p, DateTime start) => p == ReviewPeriod.day
      ? DateTime(start.year, start.month, start.day + 1)
      : DateTime(start.year, start.month, start.day + 7);

  Map<String, dynamic> toRow(String accountId) => {
        'id': id,
        'account_id': accountId,
        'period': period.name,
        'period_start': formatDate(periodStart),
        'went_well': wentWell,
        'to_improve': toImprove,
        'next_plan': nextPlan,
        'mood': mood,
      };
}