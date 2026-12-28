import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shorts_guard/models/short_platform.dart';
import 'package:shorts_guard/models/daily_usage.dart';
import 'package:shorts_guard/services/daily_limit_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DailyLimitStore.instance.setUid(null);
  });

  test('YouTube quota is five Shorts and two long videos', () {
    var usage = DailyUsage.today();
    expect(usage.remainingFor(ShortPlatform.youtubeShorts), 5);
    expect(usage.remainingFor(ShortPlatform.youtubeLong), 2);
    for (var i = 0; i < 5; i++) {
      usage = usage.withView(ShortPlatform.youtubeShorts);
    }
    expect(usage.remainingFor(ShortPlatform.youtubeShorts), 0);
    expect(usage.remainingFor(ShortPlatform.youtubeLong), 2);
    for (var i = 0; i < 2; i++) {
      usage = usage.withView(ShortPlatform.youtubeLong);
    }
    expect(usage.remainingFor(ShortPlatform.youtubeLong), 0);
  });

  test('store rejects video beyond the daily quota', () async {
    final store = DailyLimitStore.instance;
    for (var i = 0; i < 5; i++) {
      expect((await store.recordView(ShortPlatform.youtubeShorts)).outcome,
          ViewOutcome.counted);
    }
    final sixth = await store.recordView(ShortPlatform.youtubeShorts);
    expect(sixth.outcome, ViewOutcome.limitReached);
    expect(sixth.usage.countFor(ShortPlatform.youtubeShorts), 5);
    for (var i = 0; i < 2; i++) {
      expect((await store.recordView(ShortPlatform.youtubeLong)).outcome,
          ViewOutcome.counted);
    }
    final third = await store.recordView(ShortPlatform.youtubeLong);
    expect(third.outcome, ViewOutcome.limitReached);
    expect(third.usage.countFor(ShortPlatform.youtubeLong), 2);
  });

  test('native sync imports counts and blocked attempts', () async {
    final store = DailyLimitStore.instance;
    await store.syncFromNative({
      'dayKey': DailyUsage.todayKey(),
      'counts': {'tiktok': 3},
      'blockedAttempts': 4,
    });
    final usage = await store.loadUsage();
    expect(usage.countFor(ShortPlatform.tiktok), 3);
    expect(usage.blockedAttempts, 4);
  });

  test('earned minutes increase by eight for each blocked attempt', () async {
    final store = DailyLimitStore.instance;
    final first = await store.recordBlockedAttempt();
    final second = await store.recordBlockedAttempt();
    expect(first.earnedMinutes, 8);
    expect(second.earnedMinutes, 16);
  });

  test('earned minutes start at zero', () {
    expect(DailyUsage.today().earnedMinutes, 0);
  });
}
