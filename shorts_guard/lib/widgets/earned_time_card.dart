import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models/daily_usage.dart';

class EarnedTimeCard extends StatelessWidget {
  const EarnedTimeCard({required this.usage, super.key});

  final DailyUsage usage;

  @override
  Widget build(BuildContext context) {
    final earned = usage.earnedMinutes;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E5B48), Color(0xFF163E35)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'الوقت الذي كسبته اليوم',
            style: TextStyle(
              color: Color(0xFFE2F4E8),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${earned ~/ 60}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'ساعة',
                style: TextStyle(
                  color: Color(0xFFBCE4C7),
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 16),
              Text(
                '${earned % 60}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 44,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                'دقيقة',
                style: TextStyle(
                  color: Color(0xFFBCE4C7),
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            usage.blockedAttempts == 0
                ? 'كل محاولة فتح محظورة تمنحك 8 دقائق إضافية.'
                : 'منعت ${usage.blockedAttempts} محاولة فتح محظورة حتى الآن.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
