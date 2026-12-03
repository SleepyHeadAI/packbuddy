import 'package:flutter/material.dart';
import 'package:packbuddy/features/search/presentation/controllers/search_controller.dart';
import 'package:packbuddy/l10n/app_localizations.dart';
import 'package:packbuddy/core/l10n/app_l10n_lookup.dart';

/// Horizontal filter chips selector with active count indicators
class SearchFilterBar extends StatelessWidget {
  final SearchFilter selectedFilter;
  final ValueChanged<SearchFilter> onFilterSelected;
  final String languageCode;
  final Map<SearchFilter, int>? counts;

  const SearchFilterBar({
    super.key,
    required this.selectedFilter,
    required this.onFilterSelected,
    required this.languageCode,
    this.counts,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final filters = [
      SearchFilter.all,
      SearchFilter.trips,
      SearchFilter.activities,
      SearchFilter.packing,
      SearchFilter.documents,
      SearchFilter.expenses,
    ];

    return SizedBox(
      height: 38,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = filters[index];
          final isSelected = filter == selectedFilter;
          final label = _getFilterLabel(context, filter, languageCode);
          final count = counts?[filter];

          final displayText = count != null && count > 0
              ? '$label ($count)'
              : label;

          return InkWell(
            onTap: () => onFilterSelected(filter),
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? theme.colorScheme.primary
                    : (isDark
                          ? theme.colorScheme.surfaceContainer
                          : theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              child: Center(
                child: Text(
                  displayText,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String _getFilterLabel(
    BuildContext context,
    SearchFilter filter,
    String lang,
  ) {
    switch (filter) {
      case SearchFilter.all:
        return appL10nFor(lang).searchFilterAll;
      case SearchFilter.trips:
        return appL10nFor(lang).searchFilterTrips;
      case SearchFilter.activities:
        return AppLocalizations.of(context)?.searchFilterActivities ??
            'Activities';
      case SearchFilter.packing:
        return appL10nFor(lang).searchFilterPacking;
      case SearchFilter.documents:
        return appL10nFor(lang).searchFilterDocuments;
      case SearchFilter.expenses:
        return appL10nFor(lang).searchFilterExpenses;
    }
  }
}
