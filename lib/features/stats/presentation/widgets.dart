import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api_client.dart';
import '../../../ui/motion.dart';
import '../../../ui/theme.dart';

/// Small chip showing whether the API answered from its Redis cache.
class CacheBadge extends StatelessWidget {
  const CacheBadge({super.key, required this.hit});

  final bool hit;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: hit
          ? 'Servido desde la caché de Redis (X-Cache: HIT)'
          : 'Calculado en PostgreSQL y guardado en caché (X-Cache: MISS)',
      child: Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(hit ? LucideIcons.zap : LucideIcons.database, size: 16),
        label: Text(hit ? 'caché HIT' : 'caché MISS'),
        backgroundColor: hit ? Tokens.accentContainer : Tokens.surfaceHigh,
        side: BorderSide.none,
      ),
    );
  }
}

/// Standard loading / error / data rendering for an AsyncValue.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.value,
    required this.data,
    required this.onRetry,
    this.skeleton,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback onRetry;

  /// Shown with a shimmer while loading, instead of a spinner (ADR-0024).
  final Widget? skeleton;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: data,
      loading: () => skeleton == null
          ? const Center(child: CircularProgressIndicator())
          : Shimmer(child: skeleton!),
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
