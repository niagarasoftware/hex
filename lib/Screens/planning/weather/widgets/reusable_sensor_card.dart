import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

const _ink = Color(0xFF142238);
const _muted = Color(0xFF64748B);
const _panel = Color(0xFFF5F8FB);

class SensorStatusBadge extends StatelessWidget {
  final int code;

  const SensorStatusBadge({super.key, required this.code});

  @override
  Widget build(BuildContext context) {
    final label = switch (code) {
      255 => 'Normal',
      1 => 'Alert',
      2 => 'Warning',
      3 => 'Attention',
      _ => 'Unknown',
    };

    final color = switch (code) {
      255 => const Color(0xFF15803D),
      1 => const Color(0xFFDC2626),
      2 => const Color(0xFFB45309),
      3 => const Color(0xFFEA580C),
      _ => _muted,
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class SensorDailyStats extends StatelessWidget {
  final double min;
  final double max;
  final double average;
  final VoidCallback? onTap;

  const SensorDailyStats({
    super.key,
    required this.min,
    required this.max,
    required this.average,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _panel,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Current Day',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  _item('Min', min),
                  _item('Max', max),
                  _item('Average', average),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(String label, double number) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              color: _muted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            number.toStringAsFixed(2),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
        ],
      ),
    );
  }
}

class SensorPeriodRow extends StatelessWidget {
  final String title;
  final double average;
  final VoidCallback? onTap;
  final bool monthly;

  const SensorPeriodRow({
    super.key,
    required this.title,
    required this.average,
    required this.onTap,
    this.monthly = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: monthly
          ? const Color(0xFFFFF2F4)
          : const Color(0xFFF0F6FF),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 7,
          ),
          child: Row(
            children: [
              Icon(
                monthly
                    ? Icons.calendar_month_outlined
                    : Icons.calendar_today_outlined,
                size: 13,
                color: const Color(0xFF2374C6),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
              ),
              Text(
                'Avg ${average.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 10,
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 3),
              const Icon(
                Icons.chevron_right,
                size: 17,
                color: _ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class WindCompass extends StatelessWidget {
  final double angle;

  const WindCompass({super.key, required this.angle});

  @override
  Widget build(BuildContext context) {
    final normalized =
    angle.isFinite ? ((angle % 360) + 360) % 360 : 0.0;

    return SizedBox(
      width: 70,
      height: 70,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SvgPicture.asset(
            'assets/Images/Svg/winddirection.svg',
            width: 70,
            height: 70,
          ),
          AnimatedRotation(
            turns: normalized / 360,
            duration: const Duration(milliseconds: 450),
            child: Transform.translate(
              offset: const Offset(0, -16),
              child: const Icon(
                Icons.navigation,
                size: 15,
                color: Color(0xFFEF4444),
              ),
            ),
          ),
          Positioned(
            bottom: 29,
            child: Text(
              '${normalized.toStringAsFixed(0)}°',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String windDirectionName(double angle) {
  if (!angle.isFinite) return '--';

  const names = [
    'North',
    'North-East',
    'East',
    'South-East',
    'South',
    'South-West',
    'West',
    'North-West',
  ];

  final d = ((angle % 360) + 360) % 360;
  return names[((d + 22.5) ~/ 45) % 8];
}

class ReusableSensorCard extends StatelessWidget {
  final String title;
  final String unit;
  final double value;
  final int statusCode;
  final double todayMin;
  final double todayMax;
  final double todayAverage;
  final double weekAverage;
  final double monthAverage;
  final IconData icon;
  final Color accent;
  final bool isWindDirection;
  final String? wetHours;
  final VoidCallback? onWeekTap;
  final VoidCallback? onMonthTap;
  final VoidCallback? onCurrentTap;

  const ReusableSensorCard({
    super.key,
    required this.title,
    required this.unit,
    required this.value,
    required this.statusCode,
    required this.todayMin,
    required this.todayMax,
    required this.todayAverage,
    required this.weekAverage,
    required this.monthAverage,
    required this.icon,
    required this.accent,
    this.isWindDirection = false,
    this.wetHours,
    this.onWeekTap,
    this.onMonthTap,
    this.onCurrentTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLeafWetness =
    title.toLowerCase().contains('leaf wetness');

    String leafStatus = '';
    Color leafColor = Colors.transparent;

    if (isLeafWetness) {
      if (value < 10) {
        leafStatus = 'Dry';
        leafColor = Colors.red.shade700;
      } else if (value <= 30) {
        leafStatus = 'Slightly Wet';
        leafColor = Colors.orange.shade700;
      } else {
        leafStatus = 'Wet';
        leafColor = Colors.green.shade700;
      }
    }

    final normalized = value.isFinite ? value : 0.0;

    final cardContent = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: const Color(0xFFE4EAEF),
        ),
        borderRadius: BorderRadius.circular(13),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B182B40),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accent.withOpacity(.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  icon,
                  color: accent,
                  size: 17,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
              ),
              const SizedBox(width: 3),
              SensorStatusBadge(code: statusCode),
            ],
          ),

          const SizedBox(height: 8),

          if (isWindDirection)
            Row(
              children: [
                WindCompass(angle: normalized),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${normalized.toStringAsFixed(0)}°',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                      Text(
                        windDirectionName(normalized),
                        style: const TextStyle(
                          fontSize: 11,
                          color: _muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    normalized.toStringAsFixed(2),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  unit,
                  style: const TextStyle(
                    fontSize: 11,
                    color: _muted,
                  ),
                ),
                if (isLeafWetness) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: leafColor.withOpacity(.12),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Text(
                        leafStatus,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: leafColor,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),

          if (isLeafWetness &&
              wetHours != null &&
              wetHours!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Wet Duration: ${wetHours!.trim().replaceFirst('.', ':')} hrs',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Colors.black,
              ),
            ),
          ],

          const SizedBox(height: 8),

          if (!isWindDirection) ...[
            SensorDailyStats(
              min: todayMin,
              max: todayMax,
              average: todayAverage,
              onTap: onCurrentTap,
            ),
            const SizedBox(height: 6),
            SensorPeriodRow(
              title: 'Last 7 Days',
              average: weekAverage,
              onTap: onWeekTap,
            ),
            const SizedBox(height: 5),
            SensorPeriodRow(
              title: 'Last Month',
              average: monthAverage,
              monthly: true,
              onTap: onMonthTap,
            ),
          ] else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Current Direction',
                    style: TextStyle(
                      fontSize: 10,
                      color: _muted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${normalized.toStringAsFixed(0)}° ${windDirectionName(normalized)}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    if (isWindDirection) {
      return InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onCurrentTap,
        child: cardContent,
      );
    }

    return cardContent;
  }
}
