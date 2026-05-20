import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/queue_provider.dart';
import 'queue_panel.dart';

class QueuePreviewPage extends ConsumerWidget {
  const QueuePreviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(queueItemsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Queue')),
      body:
          items.isEmpty
              ? const _EmptyQueuePreview()
              : const SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 10, 16, 18),
                  child: QueuePanel(expanded: true),
                ),
              ),
    );
  }
}

class _EmptyQueuePreview extends StatelessWidget {
  const _EmptyQueuePreview();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.queue_music_rounded,
              size: 44,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'Queue is empty',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Play a song or add tracks to see what is coming next.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.62),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
