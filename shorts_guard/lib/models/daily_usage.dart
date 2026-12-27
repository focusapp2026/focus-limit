import 'short_platform.dart';

class DailyUsage {
  const DailyUsage({
    required this.dayKey,
    required this.counts,
    this.blockedAttempts = 0,
  });

  factory DailyUsage.today() => DailyUsage(dayKey: todayKey(), counts: const {});

  final String dayKey;
  final Map<String, int> counts;
  final int blockedAttempts;

  static String todayKey([DateTime? date]) {
    final now = date ?? DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  static Duration timeUntilReset([DateTime? now]) {
    final current = now ?? DateTime.now();
    final nextMidnight = DateTime(current.year, current.month, current.day + 1);
    return nextMidnight.difference(current);
  }

  int countFor(ShortPlatform platform) => counts[platform.name] ?? 0;

  int remainingFor(ShortPlatform platform) =>
      (platform.dailyLimit - countFor(platform)).clamp(0, platform.dailyLimit);

  int get estimatedWatchedMinutes => ShortPlatform.values.fold(
    0,
    (total, platform) => total + countFor(platform) * platform.estimatedMinutes,
  );

  int get earnedMinutes =>
      blockedAttempts * 8 + (90 - estimatedWatchedMinutes).clamp(0, 90);

  DailyUsage withView(ShortPlatform platform) => DailyUsage(
    dayKey: dayKey,
    counts: {
      ...counts,
      platform.name: countFor(platform) + 1,
    },
    blockedAttempts: blockedAttempts,
  );

  DailyUsage withBlockedAttempt() => DailyUsage(
    dayKey: dayKey,
    counts: counts,
    blockedAttempts: blockedAttempts + 1,
  );

  DailyUsage setBlockedAttempts(int value) => DailyUsage(
    dayKey: dayKey,
    counts: counts,
    blockedAttempts: value < 0 ? 0 : value,
  );

  DailyUsage setCount(ShortPlatform platform, int value) => DailyUsage(
    dayKey: dayKey,
    counts: {
      ...counts,
      platform.name: value.clamp(0, platform.dailyLimit).toInt(),
    },
    blockedAttempts: blockedAttempts,
  );

  DailyUsage merge(DailyUsage other) {
    final mergedCounts = <String, int>{
      for (final platform in ShortPlatform.values)
        platform.name: countFor(platform)
            .clamp(0, platform.dailyLimit)
            .toInt() >= other.countFor(platform)
                .clamp(0, platform.dailyLimit)
                .toInt()
            ? countFor(platform).clamp(0, platform.dailyLimit).toInt()
            : other.countFor(platform).clamp(0, platform.dailyLimit).toInt(),
    };
    return DailyUsage(
      dayKey: dayKey,
      counts: mergedCounts,
      blockedAttempts:
          blockedAttempts > other.blockedAttempts
          ? blockedAttempts
          : other.blockedAttempts,
    );
  }

  factory DailyUsage.fromJson(Map<String, dynamic> json) => DailyUsage(
    dayKey: json['dayKey'] as String,
    counts: (json['counts'] as Map<String, dynamic>).map(
      (platform, count) => MapEntry(platform, (count as num).toInt()),
    ),
    blockedAttempts: (json['blockedAttempts'] as num?)?.toInt() ?? 0,
  );

  Map<String, Object?> toJson() => {
    'dayKey': dayKey,
    'counts': counts,
    'blockedAttempts': blockedAttempts,
  };
}
