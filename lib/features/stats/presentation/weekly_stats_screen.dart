import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/stats_repository.dart';
import '../../../ui/motion.dart';
import '../../../ui/theme.dart';
import 'widgets.dart';

class WeeklyStatsScreen extends ConsumerWidget {
  const WeeklyStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(weeklyStatsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tu semana'),
        actions: [
          if (stats.hasValue) CacheBadge(hit: stats.requireValue.cacheHit),
          IconButton(
            tooltip: 'Recargar',
            onPressed: () => ref.invalidate(weeklyStatsProvider),
            icon: const Icon(LucideIcons.refreshCw),
          ),
        ],
      ),
      body: AsyncBody(
        value: stats,
        onRetry: () => ref.invalidate(weeklyStatsProvider),
        data: (result) => _WeeklyContent(weeks: result.data),
        skeleton: const _WeeklySkeleton(),
      ),
    );
  }
}

class _WeeklyContent extends StatefulWidget {
  const _WeeklyContent({required this.weeks});

  final List<WeekStat> weeks;

  @override
  State<_WeeklyContent> createState() => _WeeklyContentState();
}

class _WeeklyContentState extends State<_WeeklyContent> {
  // Bars start at zero and grow on the first frame (ADR-0024).
  bool _grown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _grown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final weeks = widget.weeks;
    final theme = Theme.of(context);
    final totalWorkouts = weeks.fold<int>(0, (sum, w) => sum + w.workouts);
    final totalMinutes = weeks.fold<int>(0, (sum, w) => sum + w.minutes);
    final totalVolume = weeks.fold<double>(0, (sum, w) => sum + w.volumeKg);
    final maxVolume = weeks.map((w) => w.volumeKg).fold<double>(0, (a, b) => a > b ? a : b);
    final number = NumberFormat.decimalPattern('es');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (i, (label, value)) in [
              ('Entrenos', totalWorkouts),
              ('Minutos', totalMinutes),
              ('Volumen (kg)', totalVolume.round()),
            ].indexed)
              Rise(
                index: i,
                child: _Kpi(label: label, value: value, format: number.format),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Volumen por semana (series × reps × kg)', style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        SizedBox(
          height: 280,
          child: BarChart(
            duration: Motion.slow,
            curve: Motion.rise,
            BarChartData(
              maxY: maxVolume == 0 ? 100 : maxVolume * 1.2,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    const FlLine(color: Tokens.surfaceHigh, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => Tokens.surfaceHighest,
                  getTooltipItem: (group, _, rod, _) {
                    final week = weeks[group.x];
                    return BarTooltipItem(
                      '${number.format(rod.toY.round())} kg\n'
                      '${week.workouts} entrenos · ${week.minutes} min',
                      const TextStyle(color: Colors.white),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    // Skip the off-grid label at the top (maxY has 20% headroom), it overlaps.
                    getTitlesWidget: (value, meta) =>
                        value == meta.max && value % meta.appliedInterval != 0
                        ? const SizedBox.shrink()
                        : SideTitleWidget(meta: meta, child: Text(meta.formattedValue)),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) => Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        DateFormat('d MMM', 'es').format(weeks[value.toInt()].weekStart),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (final (i, week) in weeks.indexed)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: _grown || Motion.reduced(context) ? week.volumeKg : 0,
                        width: 26,
                        // Only the current week stands out; the rest are context (ADR-0023).
                        color: i == weeks.length - 1 ? Tokens.accent : Tokens.surfaceHighest,
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, required this.format});

  final String label;
  final num value;
  final String Function(num) format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 180,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              CountUp(value: value, format: format, style: theme.textTheme.headlineSmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklySkeleton extends StatelessWidget {
  const _WeeklySkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: const [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SkeletonBox(width: 180, height: 84, radius: Tokens.radiusCard),
            SkeletonBox(width: 180, height: 84, radius: Tokens.radiusCard),
            SkeletonBox(width: 180, height: 84, radius: Tokens.radiusCard),
          ],
        ),
        SizedBox(height: 24),
        SkeletonBox(width: 260, height: 18),
        SizedBox(height: 16),
        SkeletonBox(height: 280, radius: Tokens.radiusCard),
      ],
    );
  }
}
