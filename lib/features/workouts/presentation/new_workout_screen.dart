import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api_client.dart';
import '../../stats/data/stats_repository.dart';
import '../data/models.dart';
import '../data/workouts_repository.dart';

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
      // The stats screens stay alive in the shell's IndexedStack: mark them stale
      // so they refetch now (troubleshooting #11).
      ref
        ..invalidate(weeklyStatsProvider)
        ..invalidate(recordsProvider)
        ..invalidate(progressProvider);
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
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo entreno')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 200,
                          child: DropdownButtonFormField<WorkoutType>(
                            initialValue: _type,
                            decoration: const InputDecoration(labelText: 'Tipo'),
                            items: [
                              for (final t in WorkoutType.values)
                                DropdownMenuItem(value: t, child: Text(t.label)),
                            ],
                            onChanged: (t) => setState(() => _type = t!),
                          ),
                        ),
                        SizedBox(
                          width: 140,
                          child: TextFormField(
                            controller: _duration,
                            decoration: const InputDecoration(labelText: 'Duración (min)'),
                            inputFormatters: digits,
                            validator: _positiveInt,
                          ),
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.event),
                          label: Text(DateFormat('d MMM y, HH:mm', 'es').format(_performedAt)),
                          onPressed: () async {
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
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text('Ejercicios', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    for (final (index, row) in _rows.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextFormField(
                                controller: row.name,
                                decoration: const InputDecoration(labelText: 'Ejercicio'),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty) ? 'Obligatorio' : null,
                              ),
                            ),
                            const SizedBox(width: 8),
                            for (final (label, controller) in [
                              ('Series', row.sets),
                              ('Reps', row.reps),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: SizedBox(
                                  width: 72,
                                  child: TextFormField(
                                    controller: controller,
                                    decoration: InputDecoration(labelText: label),
                                    inputFormatters: digits,
                                    validator: _positiveInt,
                                  ),
                                ),
                              ),
                            SizedBox(
                              width: 96,
                              child: TextFormField(
                                controller: row.weight,
                                decoration: const InputDecoration(labelText: 'Kg'),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Quitar',
                              onPressed: _rows.length == 1
                                  ? null
                                  : () => setState(() => _rows.removeAt(index).dispose()),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                          ],
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _rows.add(_ExerciseRow())),
                        icon: const Icon(Icons.add),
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
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check),
                      label: const Text('Guardar entreno'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
