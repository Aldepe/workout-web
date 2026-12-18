import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/stats_repository.dart';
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
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: AsyncBody(
        value: stats,
        onRetry: () => ref.invalidate(weeklyStatsProvider),
        data: (result) => _WeeklyContent(weeks: result.data),
      ),
    );
  }
}

class _WeeklyContent extends StatelessWidget {
  const _WeeklyContent({required this.weeks});

  final List<WeekStat> weeks;

  @override
  Widget build(BuildContext context) {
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
            _Kpi(label: 'Entrenos', value: '$totalWorkouts'),
            _Kpi(label: 'Minutos', value: number.format(totalMinutes)),
            _Kpi(label: 'Volumen (kg)', value: number.format(totalVolume.round())),
          ],
        ),
        const SizedBox(height: 24),
        Text('Volumen por semana (series × reps × kg)', style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        SizedBox(
          height: 280,
          child: BarChart(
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
                        toY: week.volumeKg,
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
  const _Kpi({required this.label, required this.value});

  final String label;
  final String value;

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
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(fontFeatures: Tokens.tabular),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
