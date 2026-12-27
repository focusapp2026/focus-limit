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

  test('يبلغ عن القفل عند الفيديو الذي يتجاوز الحد فقط', () async {
    final store = DailyLimitStore.instance;

    for (var index = 0; index < 5; index++) {
      final result = await store.recordView(ShortPlatform.tiktok);
      expect(result.outcome, ViewOutcome.counted);
    }
    final sixth = await store.recordView(ShortPlatform.tiktok);
    expect(sixth.outcome, ViewOutcome.limitReached);
    expect(sixth.usage.countFor(ShortPlatform.tiktok), 5);

    for (var index = 0; index < 2; index++) {
      final result = await store.recordView(ShortPlatform.youtubeLong);
      expect(result.outcome, ViewOutcome.counted);
    }
    final third = await store.recordView(ShortPlatform.youtubeLong);
    expect(third.outcome, ViewOutcome.limitReached);
    expect(third.usage.countFor(ShortPlatform.youtubeLong), 2);
  });

  test('مزامنة المحاولات المحظورة تستورد العدد الأصلي كاملاً', () async {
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

  test('كل محاولة محظورة تزيد الوقت المكتسب', () async {
    final store = DailyLimitStore.instance;

    final before = await store.recordBlockedAttempt();
    final after = await store.recordBlockedAttempt();

    expect(before.blockedAttempts, 1);
    expect(after.blockedAttempts, 2);
    expect(after.earnedMinutes - before.earnedMinutes, 8);
  });
}
