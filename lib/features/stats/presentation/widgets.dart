import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api_client.dart';

/// Small chip showing whether the API answered from its Redis cache.
class CacheBadge extends StatelessWidget {
  const CacheBadge({super.key, required this.hit});

  final bool hit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: hit
          ? 'Servido desde la caché de Redis (X-Cache: HIT)'
          : 'Calculado en PostgreSQL y guardado en caché (X-Cache: MISS)',
      child: Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(hit ? Icons.bolt : Icons.storage, size: 16),
        label: Text(hit ? 'caché HIT' : 'caché MISS'),
        backgroundColor: hit ? scheme.tertiaryContainer : scheme.surfaceContainerHighest,
      ),
    );
  }
}

/// Standard loading / error / data rendering for an AsyncValue.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({super.key, required this.value, required this.data, required this.onRetry});

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: data,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(describeError(error)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
