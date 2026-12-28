import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/daily_usage.dart';
import '../models/short_platform.dart';
import '../services/daily_limit_store.dart';
import '../services/native_guard.dart';
import '../widgets/earned_time_card.dart';
import '../widgets/platform_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final DailyLimitStore _store = DailyLimitStore.instance;
  DailyUsage? _usage;
  String? _loadError;
  bool _accessibilityEnabled = false;
  Timer? _midnightRefresh;
  StreamSubscription<dynamic>? _accessibilitySubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store.setUid(FirebaseAuth.instance.currentUser?.uid);
    _accessibilitySubscription = NativeGuard.onUsageChanged(_handleNativeSnapshot);
    _refreshUsage();
    _refreshAccessibilityState();
    _scheduleMidnightRefresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshUsage();
      _refreshAccessibilityState();
      _scheduleMidnightRefresh();
    }
  }

  @override
  void dispose() {
    _midnightRefresh?.cancel();
    _accessibilitySubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _handleNativeSnapshot(Map<String, dynamic> snapshot) async {
    try {
      await _store.syncFromNative(snapshot);
      await _refreshUsage();
    } catch (_) {
      // The next sync attempt merges both sides again.
    }
  }

  Future<void> _refreshUsage() async {
    try {
      final usage = await _store.loadUsage();
      if (!mounted) return;
      setState(() {
        _usage = usage;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadError = 'تعذر تحميل بياناتك. حاول مجددًا.');
    }
  }

  Future<void> _refreshAccessibilityState() async {
    final enabled = await NativeGuard.isAccessibilityEnabled();
    if (!mounted) return;
    setState(() => _accessibilityEnabled = enabled);
  }

  void _scheduleMidnightRefresh() {
    _midnightRefresh?.cancel();
    _midnightRefresh = Timer(
      DailyUsage.timeUntilReset() + const Duration(seconds: 1),
      () async {
        await _refreshUsage();
        if (mounted) _scheduleMidnightRefresh();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final usage = _usage;

    if (usage == null) {
      return Scaffold(
        body: Center(
          child: _loadError == null
              ? const CircularProgressIndicator(color: PymColors.forest)
              : Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Color(0xFF9B443B),
                        size: 44,
                      ),
                      const SizedBox(height: 14),
                      Text(_loadError!, textAlign: TextAlign.center),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: () {
                          setState(() => _loadError = null);
                          _refreshUsage();
                        },
                        child: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('قفل أخضر')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshUsage,
          color: PymColors.forest,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
            children: [
              EarnedTimeCard(usage: usage),
              const SizedBox(height: 18),
              _AccessibilityCard(
                isEnabled: _accessibilityEnabled,
                onOpenSettings: () async {
                  await NativeGuard.openAccessibilitySettings();
                  await Future<void>.delayed(const Duration(seconds: 1));
                  await _refreshAccessibilityState();
                },
              ),
              const SizedBox(height: 24),
              const Text(
                'حدود اليوم',
                style: TextStyle(
                  color: PymColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'افتح المنصة من هنا، وسيتابع قفل أخضر عدد الفيديوهات المسموح بها.',
                style: TextStyle(color: Color(0xFF68736D), height: 1.5),
              ),
              const SizedBox(height: 18),
              for (final platform in ShortPlatform.values) ...[
                PlatformCard(
                  platform: platform,
                  usage: usage,
                  onOpen: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final opened = await NativeGuard.openPlatform(
                      platform.androidPackage,
                    );
                    if (!opened && messenger.mounted) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('التطبيق غير مثبت أو تعذر فتحه.'),
                        ),
                      );
                    }
                  },
                  onReset: _refreshUsage,
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 12),
              const Text(
                'تُحفظ أرقامك على الهاتف وتُزامن مع حسابك، ويتجدد الحد عند منتصف الليل.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF7C867F),
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessibilityCard extends StatelessWidget {
  const _AccessibilityCard({required this.isEnabled, required this.onOpenSettings});

  final bool isEnabled;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE7EAE4)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: (isEnabled ? const Color(0xFF246A55) : const Color(0xFF9B443B))
                  .withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isEnabled ? Icons.visibility_rounded : Icons.visibility_off_rounded,
              color: isEnabled ? const Color(0xFF246A55) : const Color(0xFF9B443B),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'إذن إمكانية الوصول',
                  style: TextStyle(
                    color: PymColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isEnabled
                      ? 'مفعّل. تتم مراقبة الفيديوهات تلقائيًا.'
                      : 'غير مفعّل. فعّله ليعمل العداد داخل التطبيقات.',
                  style: const TextStyle(
                    color: Color(0xFF68736D),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: isEnabled ? null : onOpenSettings,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: Text(isEnabled ? 'مفعّل' : 'تفعيل'),
          ),
        ],
      ),
    );
  }
}
