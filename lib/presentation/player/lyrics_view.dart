import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/lyrics.dart';
import '../../data/models/song.dart';
import '../../data/repositories/lyrics_repository.dart';
import '../../providers/lyrics_provider.dart';
import '../../providers/now_playing_provider.dart';
import '../../providers/settings_provider.dart';

class LyricsView extends ConsumerWidget {
  const LyricsView({super.key, required this.song});

  final Song song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final request = LyricsRequest.fromSong(song);

    if (!settings.lyricsEnabled) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lyrics_outlined,
                size: 44,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                'Lyrics Layer is off',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              const Text(
                'Turn it on to show synced and plain lyrics in the player.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed:
                    () => ref
                        .read(appSettingsProvider.notifier)
                        .toggleLyrics(true),
                child: const Text('Enable Lyrics'),
              ),
            ],
          ),
        ),
      );
    }

    final lyrics = ref.watch(lyricsProvider(request));
    return lyrics.when(
      loading: () => const _LyricsLoading(),
      error:
          (error, _) => _LyricsError(
            message: '$error',
            onRetry: () async {
              final repository = await ref.read(
                lyricsRepositoryProvider.future,
              );
              await repository.getLyrics(request, forceRefresh: true);
              ref.invalidate(lyricsProvider(request));
              ref.invalidate(lyricsCacheStatsProvider);
            },
          ),
      data: (entry) {
        if (!entry.hasLyrics) {
          return _LyricsEmpty(
            onRetry: () async {
              final repository = await ref.read(
                lyricsRepositoryProvider.future,
              );
              await repository.getLyrics(request, forceRefresh: true);
              ref.invalidate(lyricsProvider(request));
              ref.invalidate(lyricsCacheStatsProvider);
            },
          );
        }

        if (entry.syncedLines.isNotEmpty) {
          final position = ref.watch(
            nowPlayingProvider.select((state) => state.position),
          );
          final activeIndex = lyricLineIndexForPosition(
            entry.syncedLines,
            position,
          );
          return Column(
            children: [
              SwitchListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: const Text('Auto-scroll'),
                value: settings.lyricsAutoScroll,
                onChanged:
                    ref
                        .read(appSettingsProvider.notifier)
                        .toggleLyricsAutoScroll,
              ),
              Expanded(
                child: _SyncedLyricsList(
                  lines: entry.syncedLines,
                  activeIndex: activeIndex,
                  autoScroll: settings.lyricsAutoScroll,
                ),
              ),
            ],
          );
        }

        return _PlainLyricsView(text: entry.lyricsText ?? '');
      },
    );
  }
}

class _LyricsLoading extends StatelessWidget {
  const _LyricsLoading();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 24),
      child: Column(
        children: List.generate(8, (index) {
          return Container(
            height: 18,
            width: index.isEven ? double.infinity : 220,
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
            ),
          );
        }),
      ),
    );
  }
}

class _LyricsEmpty extends StatelessWidget {
  const _LyricsEmpty({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _CenteredLyricsState(
      icon: Icons.search_off_rounded,
      title: 'Lyrics not available',
      subtitle:
          'Octune could not find a confident lyrics match for this track.',
      actionLabel: 'Try Again',
      onAction: onRetry,
    );
  }
}

class _LyricsError extends StatelessWidget {
  const _LyricsError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _CenteredLyricsState(
      icon: Icons.error_outline_rounded,
      title: 'Could not load lyrics',
      subtitle: message,
      actionLabel: 'Retry',
      onAction: onRetry,
    );
  }
}

class _CenteredLyricsState extends StatefulWidget {
  const _CenteredLyricsState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final Future<void> Function() onAction;

  @override
  State<_CenteredLyricsState> createState() => _CenteredLyricsStateState();
}

class _CenteredLyricsStateState extends State<_CenteredLyricsState> {
  var _isBusy = false;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              widget.icon,
              size: 44,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(widget.subtitle, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed:
                  _isBusy
                      ? null
                      : () async {
                        setState(() => _isBusy = true);
                        try {
                          await widget.onAction();
                        } catch (error) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Lyrics retry failed: $error'),
                              ),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _isBusy = false);
                        }
                      },
              child:
                  _isBusy
                      ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : Text(widget.actionLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlainLyricsView extends StatelessWidget {
  const _PlainLyricsView({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 32),
        child: SelectableText(
          text,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(height: 1.55),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _SyncedLyricsList extends StatefulWidget {
  const _SyncedLyricsList({
    required this.lines,
    required this.activeIndex,
    required this.autoScroll,
  });

  final List<SyncedLyricLine> lines;
  final int activeIndex;
  final bool autoScroll;

  @override
  State<_SyncedLyricsList> createState() => _SyncedLyricsListState();
}

class _SyncedLyricsListState extends State<_SyncedLyricsList> {
  final _scrollController = ScrollController();
  final _keys = <int, GlobalKey>{};
  Timer? _scrollDebounce;

  @override
  void didUpdateWidget(covariant _SyncedLyricsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoScroll && widget.activeIndex != oldWidget.activeIndex) {
      _scheduleScroll();
    }
  }

  @override
  void dispose() {
    _scrollDebounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleScroll() {
    if (widget.activeIndex < 0) return;
    _scrollDebounce?.cancel();
    _scrollDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      final context = _keys[widget.activeIndex]?.currentContext;
      if (context == null) return;
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: 0.45,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 44),
      itemCount: widget.lines.length,
      itemBuilder: (context, index) {
        final isActive = index == widget.activeIndex;
        final line = widget.lines[index];
        final key = _keys.putIfAbsent(index, GlobalKey.new);
        return AnimatedDefaultTextStyle(
          key: key,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          style: (theme.textTheme.titleLarge ?? const TextStyle()).copyWith(
            height: 1.35,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
            color:
                isActive
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface.withValues(alpha: 0.55),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Text(line.text, textAlign: TextAlign.center),
          ),
        );
      },
    );
  }
}
