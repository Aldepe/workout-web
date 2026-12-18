import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api_client.dart';
import '../../stats/data/stats_repository.dart';
import '../data/models.dart';
import '../data/workouts_repository.dart';
import '../../../ui/motion.dart';
import '../../../ui/theme.dart';

class NewWorkoutScreen extends ConsumerStatefulWidget {
  const NewWorkoutScreen({super.key});

  @override
  ConsumerState<NewWorkoutScreen> createState() => _NewWorkoutScreenState();
}

class _ExerciseRow {
  final name = TextEditingController();
  final sets = TextEditingController(text: '3');
  final reps = TextEditingController(text: '10');
  final weight = TextEditingController();

  void dispose() {
    for (final c in [name, sets, reps, weight]) {
      c.dispose();
    }
  }
}

class _NewWorkoutScreenState extends ConsumerState<NewWorkoutScreen> {
  /// One key per intent to create (ADR-0012): generated when the form opens and
  /// reused on double taps and retries, so the API stores the workout once.
  final String _idempotencyKey = const Uuid().v4();

  final _formKey = GlobalKey<FormState>();
  final _duration = TextEditingController(text: '60');
  final _notes = TextEditingController();
  final _rows = [_ExerciseRow()];
  WorkoutType _type = WorkoutType.strength;
  DateTime _performedAt = DateTime.now();
  bool _saving = false;
  bool _saved = false;
  String? _error;

  @override
  void dispose() {
    _duration.dispose();
    _notes.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = WorkoutDraft(
      type: _type,
      performedAt: _performedAt,
      durationMinutes: int.parse(_duration.text),
      notes: _notes.text.trim(),
      exercises: [
        for (final row in _rows)
          Exercise(
            name: row.name.text.trim(),
            sets: int.parse(row.sets.text),
            reps: int.parse(row.reps.text),
            weightKg: row.weight.text.trim().replaceAll(',', '.'),
          ),
      ],
    );
    try {
      await ref.read(workoutsRepositoryProvider).create(draft, idempotencyKey: _idempotencyKey);
      // The stats providers outlive their screens (not autoDispose): mark them stale
      // so they refetch now (troubleshooting #11).
      ref
        ..invalidate(weeklyStatsProvider)
        ..invalidate(recordsProvider)
        ..invalidate(progressProvider);
      if (!mounted) return;
      // Show the check being drawn before closing, so the save is felt (ADR-0024).
      setState(() => _saved = true);
      await Future<void>.delayed(Motion.reduced(context) ? Motion.fast : Motion.slow * 1.4);
      if (mounted) Navigator.of(context).pop(true);
    } on DioException catch (e) {
      // 409: a previous attempt with this same key is still being processed.
      final message = e.response?.statusCode == 409
          ? 'Guardando… el envío anterior aún se está procesando. Reintenta en un momento.'
          : describeError(e);
      setState(() => _error = message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _positiveInt(String? value) {
    final n = int.tryParse(value ?? '');
    return (n == null || n < 1) ? 'Mín. 1' : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo entreno')),
      body: Stack(
        children: [
          _form(theme),
          if (_saved)
            const Positioned.fill(
              child: ColoredBox(
                color: Tokens.background,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedCheck(),
                      SizedBox(height: 16),
                      Text('Entreno guardado', style: TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _form(ThemeData theme) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in WorkoutType.values)
                        ChoiceChip(
                          label: Text(t.label),
                          selected: _type == t,
                          showCheckmark: false,
                          labelStyle: TextStyle(color: _type == t ? Colors.white : null),
                          onSelected: (_) => setState(() => _type = t),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 150,
                        child: TextFormField(
                          controller: _duration,
                          decoration: const InputDecoration(labelText: 'Duración (min)'),
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          validator: _positiveInt,
                        ),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(LucideIcons.calendar, size: 18),
                        label: Text(DateFormat('d MMM y, HH:mm', 'es').format(_performedAt)),
                        onPressed: _pickDate,
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Text('Ejercicios', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 520;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!compact) const _ExerciseHeader(),
                          for (final (index, row) in _rows.indexed)
                            _ExerciseRowView(
                              key: ObjectKey(row),
                              number: index + 1,
                              row: row,
                              compact: compact,
                              validator: _positiveInt,
                              onRemove: _rows.length == 1
                                  ? null
                                  : () => setState(() => _rows.removeAt(index).dispose()),
                            ),
                        ],
                      );
                    },
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _rows.add(_ExerciseRow())),
                      icon: const Icon(LucideIcons.plus),
                      label: const Text('Añadir ejercicio'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notes,
                    decoration: const InputDecoration(labelText: 'Notas'),
                    maxLines: 2,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                  ],
                  const SizedBox(height: 24),
                  Align(
                    child: ArrowButton(
                      label: 'Guardar entreno',
                      icon: LucideIcons.arrowRight,
                      busy: _saving || _saved,
                      onPressed: _save,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _performedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (date != null) {
      setState(
        () => _performedAt = DateTime(
          date.year,
          date.month,
          date.day,
          _performedAt.hour,
          _performedAt.minute,
        ),
      );
    }
  }
}

/// Column widths of the exercise table, shared by the header and every row.
abstract final class _Cols {
  static const number = 32.0;
  static const sets = 72.0;
  static const reps = 72.0;
  static const weight = 88.0;
  static const action = 40.0;
  static const gap = 8.0;
}

class _ExerciseHeader extends StatelessWidget {
  const _ExerciseHeader();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: Tokens.textMuted, letterSpacing: 1.1);
    Widget cell(String text, double width) => SizedBox(
      width: width,
      child: Text(text, textAlign: TextAlign.center, style: style),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      child: Row(
        children: [
          cell('#', _Cols.number),
          const SizedBox(width: _Cols.gap),
          Expanded(child: Text('EJERCICIO', style: style)),
          const SizedBox(width: _Cols.gap),
          cell('SERIES', _Cols.sets),
          const SizedBox(width: _Cols.gap),
          cell('REPES', _Cols.reps),
          const SizedBox(width: _Cols.gap),
          cell('KG', _Cols.weight),
          const SizedBox(width: _Cols.action),
        ],
      ),
    );
  }
}

/// One exercise as a row of cells (ADR-0023): sets, reps and weight are stored
/// per exercise by the API, so a row is an exercise, not a single set.
class _ExerciseRowView extends StatelessWidget {
  const _ExerciseRowView({
    super.key,
    required this.number,
    required this.row,
    required this.compact,
    required this.validator,
    required this.onRemove,
  });

  final int number;
  final _ExerciseRow row;
  final bool compact;
  final FormFieldValidator<String> validator;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final digits = [FilteringTextInputFormatter.digitsOnly];
    final name = TextFormField(
      controller: row.name,
      decoration: const InputDecoration(hintText: 'Ejercicio', fillColor: Tokens.surfaceHighest),
      validator: (v) => (v == null || v.trim().isEmpty) ? 'Obligatorio' : null,
    );
    final cells = [
      _Cell(
        controller: row.sets,
        width: _Cols.sets,
        hint: compact ? 'series' : null,
        formatters: digits,
        validator: validator,
      ),
      const SizedBox(width: _Cols.gap),
      _Cell(
        controller: row.reps,
        width: _Cols.reps,
        hint: compact ? 'repes' : null,
        formatters: digits,
        validator: validator,
      ),
      const SizedBox(width: _Cols.gap),
      _Cell(
        controller: row.weight,
        width: _Cols.weight,
        hint: 'kg',
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      SizedBox(
        width: _Cols.action,
        child: IconButton(
          tooltip: 'Quitar',
          onPressed: onRemove,
          icon: const Icon(LucideIcons.x, size: 18),
        ),
      ),
    ];
    final badge = Container(
      width: _Cols.number,
      height: _Cols.number,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: Tokens.surfaceHighest, shape: BoxShape.circle),
      child: Text('$number', style: const TextStyle(fontWeight: FontWeight.w600)),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Tokens.surfaceHigh, borderRadius: BorderRadius.circular(14)),
      child: compact
          ? Column(
              children: [
                Row(
                  children: [
                    badge,
                    const SizedBox(width: _Cols.gap),
                    Expanded(child: name),
                  ],
                ),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: cells),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 8), child: badge),
                const SizedBox(width: _Cols.gap),
                Expanded(child: name),
                const SizedBox(width: _Cols.gap),
                ...cells,
              ],
            ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.controller,
    required this.width,
    this.hint,
    this.formatters,
    this.validator,
    this.keyboardType,
  });

  final TextEditingController controller;
  final double width;
  final String? hint;
  final List<TextInputFormatter>? formatters;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TextFormField(
        controller: controller,
        textAlign: TextAlign.center,
        keyboardType: keyboardType,
        inputFormatters: formatters,
        validator: validator,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          fontFeatures: Tokens.tabular,
        ),
        decoration: InputDecoration(
          hintText: hint,
          fillColor: Tokens.background,
          errorStyle: const TextStyle(fontSize: 10),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Tokens.radiusField),
            borderSide: const BorderSide(color: Tokens.surfaceHighest),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Tokens.radiusField),
            borderSide: const BorderSide(color: Tokens.accent, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Tokens.radiusField),
            borderSide: const BorderSide(color: Tokens.danger),
          ),
        ),
      ),
    );
  }
}
