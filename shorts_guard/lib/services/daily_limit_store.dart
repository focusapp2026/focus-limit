import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/daily_usage.dart';
import '../models/short_platform.dart';

enum ViewOutcome { counted, alreadyCounted, limitReached }

typedef ViewResult = ({DailyUsage usage, ViewOutcome outcome});

class DailyLimitStore {
  DailyLimitStore._();

  static final DailyLimitStore instance = DailyLimitStore._();

  static const _usageKey = 'daily_usage_v3';

  String? _uid;

  void setUid(String? uid) => _uid = uid;

  Future<DailyUsage> loadUsage() async {
    final preferences = await SharedPreferences.getInstance();
    var usage = await _loadLocal(preferences);
    final cloud = await _loadCloud();
    if (cloud != null && cloud.dayKey == usage.dayKey) {
      usage = usage.merge(cloud);
      await _save(preferences, usage);
    }
    return usage;
  }

  Future<ViewResult> recordView(ShortPlatform platform) async {
    final preferences = await SharedPreferences.getInstance();
    final usage = await _loadLocal(preferences);
    final outcome =
        usage.remainingFor(platform) == 0
        ? ViewOutcome.limitReached
        : ViewOutcome.counted;
    final updated = outcome == ViewOutcome.counted
        ? usage.withView(platform)
        : usage;
    await _save(preferences, updated);
    unawaited(_saveCloud(updated));
    return (usage: updated, outcome: outcome);
  }

  Future<DailyUsage> recordBlockedAttempt() async {
    final preferences = await SharedPreferences.getInstance();
    final usage = await _loadLocal(preferences);
    final updated = usage.withBlockedAttempt();
    await _save(preferences, updated);
    unawaited(_saveCloud(updated));
    return updated;
  }

  Future<void> syncFromNative(Map<String, dynamic> snapshot) async {
    if (snapshot['dayKey'] != DailyUsage.todayKey()) return;
    final preferences = await SharedPreferences.getInstance();
    var usage = await _loadLocal(preferences);

    final nativeCounts = snapshot['counts'];
    if (nativeCounts is Map) {
      for (final platform in ShortPlatform.values) {
        final nativeValue = (nativeCounts[platform.name] as num?)?.toInt() ?? 0;
        if (nativeValue > usage.countFor(platform)) {
          usage = usage.setCount(platform, nativeValue);
        }
      }
    }
    final nativeBlocked = (snapshot['blockedAttempts'] as num?)?.toInt() ?? 0;
    if (nativeBlocked > usage.blockedAttempts) {
      usage = usage.setBlockedAttempts(nativeBlocked);
    }

    await _save(preferences, usage);
    unawaited(_saveCloud(usage));
  }

  Future<DailyUsage> _loadLocal(SharedPreferences preferences) async {
    final raw = preferences.getString(_usageKey);
    if (raw == null) return DailyUsage.today();

    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('بيانات رصيد اليوم تالفة.');
    }

    final savedUsage = DailyUsage.fromJson(decoded);
    if (savedUsage.dayKey != DailyUsage.todayKey()) return DailyUsage.today();
    return savedUsage;
  }

  Future<void> _save(SharedPreferences preferences, DailyUsage usage) async {
    final success = await preferences.setString(
      _usageKey,
      jsonEncode(usage.toJson()),
    );
    if (!success) throw StateError('تعذر حفظ رصيد اليوم.');
  }

  Future<DailyUsage?> _loadCloud() async {
    final uid = _uid;
    if (uid == null) return null;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('days')
          .doc(DailyUsage.todayKey())
          .get();
      final data = snapshot.data();
      if (data == null) return null;
      return DailyUsage.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCloud(DailyUsage usage) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('days')
          .doc(usage.dayKey)
          .set(usage.toJson(), SetOptions(merge: true));
    } catch (_) {
      // Kept locally; the next successful sync merges both sides.
    }
  }
}
