import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/state/load_state.dart';
import '../../data/models/lyrics.dart';
import '../../data/models/song.dart';
import '../../features/audio/application/player_bloc.dart';
import '../../features/audio/application/player_event.dart';
import '../../features/audio/application/player_state.dart';
import '../../features/lyrics/application/lyrics_bloc.dart';
import '../../features/lyrics/application/lyrics_event.dart';
import '../../features/lyrics/application/lyrics_state.dart';
import '../../features/settings/application/settings_bloc.dart';
import '../../features/settings/application/settings_event.dart';
import '../../features/settings/application/settings_state.dart';

class LyricsView extends StatelessWidget {
  const LyricsView({super.key, required this.song, this.onSyncedLyricTap});

  final Song song;
  final ValueChanged<Duration>? onSyncedLyricTap;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsBloc, AppSettingsState>(
      buildWhen:
          (previous, current) =>
              previous.lyricsEnabled != current.lyricsEnabled ||
              previous.lyricsAutoScroll != current.lyricsAutoScroll,
      builder: (context, settings) {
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
                        () => context.read<SettingsBloc>().add(
                          LyricsEnabledChanged(true),
                        ),
                    child: const Text('Enable Lyrics'),
                  ),
                ],
              ),
            ),
          );
        }

        return _LyricsContent(
          request: LyricsRequest.fromSong(song),
          autoScroll: settings.lyricsAutoScroll,
          onSyncedLyricTap: onSyncedLyricTap,
        );
      },
    );
  }
}

class _LyricsContent extends StatefulWidget {
  const _LyricsContent({
    required this.request,
    required this.autoScroll,
    this.onSyncedLyricTap,
  });

  final LyricsRequest request;
  final bool autoScroll;
  final ValueChanged<Duration>? onSyncedLyricTap;

  @override
  State<_LyricsContent> createState() => _LyricsContentState();
}

class _LyricsContentState extends State<_LyricsContent> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _LyricsContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.request != widget.request) _load();
  }

  void _load({bool forceRefresh = false}) {
    context.read<LyricsBloc>().add(
      LyricsRequested(widget.request, forceRefresh: forceRefresh),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<LyricsBloc, LyricsState, LoadState<LyricsEntry>>(
      selector: (state) => state.entry(widget.request),
      builder:
          (context, lyrics) => lyrics.when(
            loading: () => const _LyricsLoading(),
            error:
                (error, _) => _LyricsError(
                  message: '$error',
                  onRetry: () async => _load(forceRefresh: true),
                ),
            data: (entry) {
              if (!entry.hasLyrics) {
                return _LyricsEmpty(
                  onRetry: () async => _load(forceRefresh: true),
                );
              }

              if (entry.syncedLines.isNotEmpty) {
                return BlocSelector<PlayerBloc, PlayerState, Duration>(
                  selector: (state) => state.position,
                  builder: (context, position) {
                    final activeIndex = lyricLineIndexForPosition(
                      entry.syncedLines,
                      position,
                    );
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: _SyncedLyricsList(
                            lines: entry.syncedLines,
                            activeIndex: activeIndex,
                            autoScroll: widget.autoScroll,
                            onLineTap: (line) {
                              final position = Duration(
                                milliseconds: line.startMs,
                              );
                              final override = widget.onSyncedLyricTap;
                              if (override != null) {
                                override(position);
                                return;
                              }
                              context.read<PlayerBloc>().add(
                                SeekRequested(position, play: true),
                              );
                            },
                          ),
                        ),
                        Positioned(
                          bottom: 16,
                          right: 16,
                          child: FloatingActionButton.small(
                            backgroundColor:
                                widget.autoScroll
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainerHigh,
                            foregroundColor:
                                widget.autoScroll
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(context).colorScheme.onSurface,
                            onPressed:
                                () => context.read<SettingsBloc>().add(
                                  LyricsAutoScrollChanged(!widget.autoScroll),
                                ),
                            tooltip:
                                widget.autoScroll
                                    ? 'Auto-scroll is On'
                                    : 'Auto-scroll is Off',
                            child: Icon(
                              widget.autoScroll
                                  ? Icons.unfold_less_rounded
                                  : Icons.unfold_more_rounded,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              }

              return _PlainLyricsView(text: entry.lyricsText ?? '');
            },
          ),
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
    required this.onLineTap,
  });

  final List<SyncedLyricLine> lines;
  final int activeIndex;
  final bool autoScroll;
  final ValueChanged<SyncedLyricLine> onLineTap;

  @override
  State<_SyncedLyricsList> createState() => _SyncedLyricsListState();
}

class _SyncedLyricsListState extends State<_SyncedLyricsList> {
  final _scrollController = ScrollController();
  final _viewportKey = GlobalKey();
  final _keys = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _scheduleAutoScroll();
  }

  @override
  void didUpdateWidget(covariant _SyncedLyricsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoScroll &&
        (widget.activeIndex != oldWidget.activeIndex ||
            widget.autoScroll != oldWidget.autoScroll ||
            widget.lines != oldWidget.lines)) {
      _scheduleAutoScroll();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleAutoScroll() {
    if (!widget.autoScroll || widget.activeIndex < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollActiveLineIntoFocus();
    });
  }

  void _scrollActiveLineIntoFocus() {
    if (!_scrollController.hasClients) return;
    final itemContext = _keys[widget.activeIndex]?.currentContext;
    final viewportContext = _viewportKey.currentContext;
    if (itemContext == null || viewportContext == null) return;

    final itemBox = itemContext.findRenderObject();
    final viewportBox = viewportContext.findRenderObject();
    if (itemBox is! RenderBox || viewportBox is! RenderBox) return;
    if (!itemBox.hasSize || !viewportBox.hasSize) return;

    final itemTop =
        itemBox.localToGlobal(Offset.zero, ancestor: viewportBox).dy;
    final clampedTarget = lyricsAutoScrollTarget(
      currentOffset: _scrollController.offset,
      itemTop: itemTop,
      itemHeight: itemBox.size.height,
      viewportHeight: viewportBox.size.height,
      minScrollExtent: _scrollController.position.minScrollExtent,
      maxScrollExtent: _scrollController.position.maxScrollExtent,
    );

    if ((clampedTarget - _scrollController.offset).abs() < 1) return;
    _scrollController.animateTo(
      clampedTarget,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView.builder(
      key: _viewportKey,
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 44),
      itemCount: widget.lines.length,
      itemBuilder: (context, index) {
        final isActive = index == widget.activeIndex;
        final line = widget.lines[index];
        final key = _keys.putIfAbsent(index, GlobalKey.new);
        return InkWell(
          key: key,
          borderRadius: BorderRadius.circular(10),
          onTap: () => widget.onLineTap(line),
          child: AnimatedDefaultTextStyle(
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
          ),
        );
      },
    );
  }
}

@visibleForTesting
double lyricsAutoScrollTarget({
  required double currentOffset,
  required double itemTop,
  required double itemHeight,
  required double viewportHeight,
  required double minScrollExtent,
  required double maxScrollExtent,
}) {
  final itemCenter = itemTop + itemHeight / 2;
  final target = currentOffset + itemCenter - viewportHeight * 0.45;
  return target.clamp(minScrollExtent, maxScrollExtent);
}
