import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

enum SearchFilter { all, local, youtube, favorites }

class SearchHeader extends StatelessWidget {
  const SearchHeader({
    super.key,
    required this.searchController,
    required this.linkController,
    required this.showLinkSearch,
    required this.selectedFilter,
    required this.onSearchSubmitted,
    required this.onSearchClear,
    required this.onLinkSubmitted,
    required this.onLinkClear,
    required this.onToggleLinkSearch,
    required this.onFilterSelected,
  });

  final TextEditingController searchController;
  final TextEditingController linkController;
  final bool showLinkSearch;
  final SearchFilter selectedFilter;
  final VoidCallback onSearchSubmitted;
  final VoidCallback onSearchClear;
  final VoidCallback onLinkSubmitted;
  final VoidCallback onLinkClear;
  final VoidCallback onToggleLinkSearch;
  final ValueChanged<SearchFilter> onFilterSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Search',
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          SearchField(
            controller: searchController,
            onSubmitted: onSearchSubmitted,
            onClear: onSearchClear,
          ),
          const SizedBox(height: 8),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState:
                showLinkSearch
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
            firstChild: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: onToggleLinkSearch,
                icon: const Icon(Icons.link_rounded),
                label: const Text('Paste YouTube link'),
              ),
            ),
            secondChild: YoutubeLinkField(
              controller: linkController,
              onSubmitted: onLinkSubmitted,
              onClear: onLinkClear,
              onCollapse: onToggleLinkSearch,
            ),
          ),
          const SizedBox(height: 10),
          SearchFilters(
            selected: selectedFilter,
            onSelected: onFilterSelected,
          ),
        ],
      ),
    );
  }
}

OutlineInputBorder _searchInputBorder({
  required double radius,
  required Color color,
  double width = 1.0,
}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide(color: color, width: width),
  );
}

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final defaultBorder = _searchInputBorder(
      radius: 28,
      color: colorScheme.onSurface.withValues(alpha: 0.08),
    );

    return SizedBox(
      height: 56,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => onSubmitted(),
        style: theme.textTheme.bodyLarge,
        decoration: InputDecoration(
          hintText: 'Search songs, artists, albums...',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Clear search',
                onPressed: onClear,
                icon: const Icon(Icons.close_rounded),
              );
            },
          ),
          filled: true,
          fillColor: colorScheme.surfaceContainer.withValues(alpha: 0.72),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          border: defaultBorder,
          enabledBorder: defaultBorder,
          focusedBorder: _searchInputBorder(
            radius: 28,
            color: colorScheme.primary,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}

class YoutubeLinkField extends StatelessWidget {
  const YoutubeLinkField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    required this.onClear,
    required this.onCollapse,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final VoidCallback onClear;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final defaultBorder = _searchInputBorder(
      radius: 16,
      color: colorScheme.onSurface.withValues(alpha: 0.08),
    );

    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.search,
        keyboardType: TextInputType.url,
        onSubmitted: (_) => onSubmitted(),
        style: theme.textTheme.bodyMedium,
        decoration: InputDecoration(
          hintText: 'Paste YouTube link',
          prefixIcon: const Icon(Icons.link_rounded),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              final hasText = value.text.trim().isNotEmpty;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasText)
                    IconButton(
                      tooltip: 'Clear YouTube link',
                      onPressed: onClear,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  IconButton(
                    tooltip: 'Find YouTube track',
                    onPressed: hasText ? onSubmitted : null,
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                  IconButton(
                    tooltip: 'Hide YouTube link field',
                    onPressed: onCollapse,
                    icon: const Icon(Icons.keyboard_arrow_up_rounded),
                  ),
                ],
              );
            },
          ),
          filled: true,
          fillColor: AppColors.surface.withValues(alpha: 0.34),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          border: defaultBorder,
          enabledBorder: defaultBorder,
          focusedBorder: _searchInputBorder(
            radius: 16,
            color: colorScheme.primary.withValues(alpha: 0.82),
            width: 1.2,
          ),
        ),
      ),
    );
  }
}

class SearchFilters extends StatelessWidget {
  const SearchFilters({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final SearchFilter selected;
  final ValueChanged<SearchFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          FilterChipButton(
            label: 'All',
            selected: selected == SearchFilter.all,
            onTap: () => onSelected(SearchFilter.all),
          ),
          FilterChipButton(
            label: 'Local',
            selected: selected == SearchFilter.local,
            onTap: () => onSelected(SearchFilter.local),
          ),
          FilterChipButton(
            label: 'YouTube',
            selected: selected == SearchFilter.youtube,
            onTap: () => onSelected(SearchFilter.youtube),
          ),
          FilterChipButton(
            label: 'Favorites',
            selected: selected == SearchFilter.favorites,
            onTap: () => onSelected(SearchFilter.favorites),
          ),
        ],
      ),
    );
  }
}

class FilterChipButton extends StatefulWidget {
  const FilterChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<FilterChipButton> createState() => _FilterChipButtonState();
}

class _FilterChipButtonState extends State<FilterChipButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    if (widget.selected) {
      _glowController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant FilterChipButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected) {
      if (widget.selected) {
        _glowController.repeat(reverse: true);
      } else {
        _glowController.stop();
      }
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: AnimatedBuilder(
        animation: _glowController,
        builder: (context, child) {
          final glowVal = _glowController.value;
          final borderGlowColor =
              Color.lerp(
                AppColors.biolumCyan,
                AppColors.biolumAqua,
                glowVal,
              )!;

          return GestureDetector(
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: widget.selected ? 1.05 : 1.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutBack,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color:
                      widget.selected
                          ? colorScheme.primary.withValues(alpha: 0.16)
                          : AppColors.surfaceGlass.withValues(alpha: 0.4),
                  border: Border.all(
                    color:
                        widget.selected
                            ? borderGlowColor.withValues(alpha: 0.8)
                            : AppColors.borderSubtle,
                    width: widget.selected ? 1.6 : 1.0,
                  ),
                  boxShadow:
                      widget.selected
                          ? [
                            BoxShadow(
                              color: borderGlowColor.withValues(
                                alpha: 0.15 + (glowVal * 0.18),
                              ),
                              blurRadius: 10 + (glowVal * 8),
                              spreadRadius: 1 + (glowVal * 1.5),
                            ),
                          ]
                          : null,
                ),
                child: Text(
                  widget.label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontSize: 13,
                    fontWeight:
                        widget.selected ? FontWeight.w900 : FontWeight.w500,
                    color:
                        widget.selected
                            ? colorScheme.primary
                            : AppColors.textMuted,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
