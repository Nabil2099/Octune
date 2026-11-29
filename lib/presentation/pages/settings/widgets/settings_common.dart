import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/state/load_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../features/downloads/application/smart_downloads_bloc.dart';
import '../../../../features/downloads/application/smart_downloads_event.dart';
import '../../../../features/downloads/application/smart_downloads_state.dart';
import '../../../../services/cache/youtube_cache_service.dart';

class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceGlass.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
            const SizedBox(height: 4),
            ...children,
          ],
        ),
      ),
    );
  }
}

class CacheLimitButton extends StatelessWidget {
  const CacheLimitButton({
    super.key,
    required this.label,
    required this.bytes,
  });

  final String label;
  final int bytes;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      SmartDownloadsBloc,
      SmartDownloadsState,
      LoadState<YoutubeCacheStats>
    >(
      selector: (state) => state.stats,
      builder: (context, statsAsync) {
        final isSelected = statsAsync.value?.maxBytes == bytes;
        void onPressed() => context.read<SmartDownloadsBloc>().add(
          CacheLimitChanged(bytes),
        );

        if (isSelected) {
          return FilledButton(onPressed: onPressed, child: Text(label));
        }
        return FilledButton.tonal(onPressed: onPressed, child: Text(label));
      },
    );
  }
}

class SliderTile extends StatelessWidget {
  const SliderTile({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$title: ${value.toStringAsFixed(2)}'),
          Slider(value: value, min: min, max: max, onChanged: onChanged),
        ],
      ),
    );
  }
}

class TransitionMixerButton extends StatelessWidget {
  const TransitionMixerButton({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  static const _padding = EdgeInsets.symmetric(horizontal: 12, vertical: 8);
  static final _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(fontSize: 11);

    if (isSelected) {
      return FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.biolumCyan,
          foregroundColor: AppColors.black,
          padding: _padding,
          shape: _shape,
        ),
        child: Text(
          label,
          style: labelStyle?.copyWith(
            fontWeight: FontWeight.w800,
            color: AppColors.black,
          ),
        ),
      );
    }

    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.7),
        side: const BorderSide(color: AppColors.borderSubtle),
        padding: _padding,
        shape: _shape,
      ),
      child: Text(
        label,
        style: labelStyle?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}
