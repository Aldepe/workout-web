import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/stats_repository.dart';
import '../../../ui/motion.dart';
import '../../../ui/theme.dart';
import 'widgets.dart';

class RecordsScreen extends ConsumerStatefulWidget {
  const RecordsScreen({super.key});

  @override
  ConsumerState<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends ConsumerState<RecordsScreen> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(recordsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Récords y progreso'),
        actions: [
          if (records.hasValue) CacheBadge(hit: records.requireValue.cacheHit),
          IconButton(
            tooltip: 'Recargar',
            onPressed: () => ref.invalidate(recordsProvider),
            icon: const Icon(LucideIcons.refreshCw),
          ),
        ],
      ),
      body: AsyncBody(
        value: records,
        onRetry: () => ref.invalidate(recordsProvider),
        skeleton: const _RecordsSkeleton(),
        data: (result) {
          if (result.data.isEmpty) {
            return const Center(child: Text('Registra ejercicios con peso para ver tus récords.'));
          }
          final selected = _selected ?? result.data.first.exercise;
          final record = result.data.firstWhere(
            (r) => r.exercise == selected,
            orElse: () => result.data.first,
          );
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: RiseSwitcher(
                  child: _RecordHero(key: ValueKey(record.exercise), record: record),
                ),
              ),
              const SizedBox(height: 20),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final (i, record) in result.data.indexed)
                      Rise(
                        key: ValueKey(record.exercise),
                        index: i,
                        child: ListTile(
                          selected: record.exercise == selected,
                          leading: Icon(
                            LucideIcons.trophy,
                            color: record.exercise == selected ? Tokens.highlight : null,
                          ),
                          title: Text(record.exercise),
                          subtitle: Text(DateFormat('d MMM y', 'es').format(record.achievedAt)),
                          trailing: Text(
                            '${record.weightKg} kg × ${record.reps}',
                            style: Theme.of(
                              context,
                            ).textTheme.titleMedium?.copyWith(fontFeatures: Tokens.tabular),
                          ),
                          onTap: () => setState(() => _selected = record.exercise),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _ProgressChart(exercise: selected),
            ],
          );
        },
      ),
    );
  }
}

class _ProgressChart extends ConsumerWidget {
  const _ProgressChart({required this.exercise});

  final String exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final progress = ref.watch(progressProvider(exercise));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Progreso · $exercise (peso máximo)', style: theme.textTheme.titleMedium),
            ),
            if (progress.hasValue) CacheBadge(hit: progress.requireValue.cacheHit),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 260,
          child: AsyncBody(
            value: progress,
            onRetry: () => ref.invalidate(progressProvider(exercise)),
            skeleton: const SkeletonBox(height: 260, radius: Tokens.radiusCard),
            data: (result) {
              final points = result.data;
              if (points.length < 2) {
                return const Center(
                  child: Text('Hacen falta al menos dos sesiones para ver la evolución.'),
                );
              }
              return LineChart(
                duration: Motion.slow,
                curve: Motion.rise,
                LineChartData(
                  gridData: FlGridData(
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) =>
                        const FlLine(color: Tokens.surfaceHigh, strokeWidth: 1),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => Tokens.surfaceHighest,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: true, reservedSize: 40),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= points.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              DateFormat('d/M').format(points[i].performedAt),
                              style: theme.textTheme.bodySmall,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,

                      preventCurveOverShooting: true,
                      barWidth: 3,
                      color: Tokens.accent,
                      dotData: FlDotData(
                        checkToShowDot: (spot, bar) => spot.x == bar.spots.last.x,
                        getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                          radius: 5,
                          color: Tokens.text,
                          strokeColor: Tokens.accent,
                          strokeWidth: 2,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: Tokens.accent.withValues(alpha: 0.18),
                      ),
                      spots: [
                        for (final (i, p) in points.indexed) FlSpot(i.toDouble(), p.maxWeightKg),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The selected record, floating like the reference's achievement cards.
class _RecordHero extends StatelessWidget {
  const _RecordHero({super.key, required this.record});

  final PersonalRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Floating(
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 24, 16),
        decoration: BoxDecoration(
          color: Tokens.surfaceHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Tokens.highlight.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.trophy, color: Tokens.highlight),
            ),
            const SizedBox(width: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(record.exercise, style: theme.textTheme.labelMedium),
                Text(
                  '${record.weightKg} kg × ${record.reps}',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Tokens.highlight,
                    fontFeatures: Tokens.tabular,
                  ),
                ),
                Text(
                  'récord · ${DateFormat('d MMM y', 'es').format(record.achievedAt)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordsSkeleton extends StatelessWidget {
  const _RecordsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: const [
        Center(child: SkeletonBox(width: 240, height: 88, radius: 20)),
        SizedBox(height: 20),
        SkeletonBox(height: 160, radius: Tokens.radiusCard),
        SizedBox(height: 24),
        SkeletonBox(height: 260, radius: Tokens.radiusCard),
      ],
    );
  }
}
