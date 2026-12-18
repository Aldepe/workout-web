import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../data/workouts_repository.dart';
import 'history_controller.dart';
import '../../../ui/motion.dart';
import '../../../ui/theme.dart';
import 'new_workout_screen.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
        ref.read(historyControllerProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(historyControllerProvider);
    final controller = ref.read(historyControllerProvider.notifier);
    final firstLoad = state.items.isEmpty && state.loading;

    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      // The pill grows into the form and shrinks back on close (ADR-0024).
      floatingActionButton: OpenContainer<bool>(
        transitionDuration: Motion.reduced(context) ? Motion.fast : Motion.slow,
        transitionType: ContainerTransitionType.fadeThrough,
        closedShape: const StadiumBorder(),
        closedColor: Tokens.text,
        closedElevation: 0,
        openColor: Tokens.background,
        middleColor: Tokens.background,
        openElevation: 0,
        tappable: false,
        onClosed: (created) {
          if (created == true) controller.refresh();
        },
        openBuilder: (context, _) => const NewWorkoutScreen(),
        closedBuilder: (context, open) => Pressable(
          child: InkWell(
            onTap: open,
            customBorder: const StadiumBorder(),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.plus, size: 20, color: Tokens.background),
                  SizedBox(width: 8),
                  Text(
                    'Nuevo entreno',
                    style: TextStyle(color: Tokens.background, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          _Filters(filters: state.filters, onChanged: controller.applyFilters),
          if (state.error != null)
            MaterialBanner(
              content: Text(state.error!),
              actions: [
                TextButton(onPressed: controller.loadMore, child: const Text('Reintentar')),
              ],
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.refresh,
              child: firstLoad
                  ? const _HistorySkeleton()
                  : state.items.isEmpty && !state.loading
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('Aún no hay entrenos. ¡Registra el primero!')),
                      ],
                    )
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: state.items.length + (state.reachedEnd ? 0 : 1),
                      itemBuilder: (context, index) {
                        if (index == state.items.length) {
                          return const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final workout = state.items[index];
                        // Keyed by id: a card cascades in once, when it first appears;
                        // later pages (index >= Motion.maxStaggered) just show up.
                        return Rise(
                          key: ValueKey(workout.id),
                          index: index,
                          child: _WorkoutCard(workout: workout),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistorySkeleton extends StatelessWidget {
  const _HistorySkeleton();

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        children: [
          for (var i = 0; i < 6; i++)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 5),
              child: SkeletonBox(height: 68, radius: Tokens.radiusCard),
            ),
        ],
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({required this.filters, required this.onChanged});

  final WorkoutFilters filters;
  final ValueChanged<WorkoutFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    final day = DateFormat('d MMM y', 'es');
    final range = filters.from == null
        ? 'Cualquier fecha'
        : '${day.format(filters.from!)} – ${day.format(filters.to!)}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(LucideIcons.calendarRange, size: 18),
              label: Text(range),
              onPressed: () async {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 1)),
                );
                if (picked != null) {
                  onChanged(WorkoutFilters(from: picked.start, to: picked.end, type: filters.type));
                }
              },
            ),
            for (final type in WorkoutType.values)
              FilterChip(
                label: Text(type.label),
                selected: filters.type == type,
                onSelected: (selected) => onChanged(
                  WorkoutFilters(from: filters.from, to: filters.to, type: selected ? type : null),
                ),
              ),
            if (filters.from != null || filters.type != null)
              TextButton(
                onPressed: () => onChanged(const WorkoutFilters()),
                child: const Text('Limpiar filtros'),
              ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.workout});

  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: Tokens.accentContainer,
          foregroundColor: Tokens.onAccentContainer,
          child: Text(workout.type.label.characters.first),
        ),
        title: Text(
          '${workout.type.label} · ${workout.durationMinutes} min',
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Text(DateFormat("EEEE d 'de' MMMM, HH:mm", 'es').format(workout.performedAt)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          for (final e in workout.exercises)
            ListTile(
              dense: true,
              title: Text(e.name),
              trailing: Text(
                '${e.sets} × ${e.reps}${e.weightKg == null ? '' : ' · ${e.weightKg} kg'}',
                style: theme.textTheme.bodyMedium?.copyWith(fontFeatures: Tokens.tabular),
              ),
            ),
          if (workout.notes.isNotEmpty)
            Align(alignment: Alignment.centerLeft, child: Text(workout.notes)),
        ],
      ),
    );
  }
}
