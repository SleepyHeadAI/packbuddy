import 'package:flutter/material.dart';

/// The one drag handle every modal bottom sheet uses: same size, colour role and shape app-wide.
///
/// Decorative (the sheet itself is draggable and dismissible), so it is hidden from screen
/// readers. [margin] keeps each sheet's own spacing around the pill.
class AppSheetHandle extends StatelessWidget {
  const AppSheetHandle({super.key, this.margin});

  final EdgeInsetsGeometry? margin;

  static const double width = 40;
  static const double height = 4;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: width,
        height: height,
        margin: margin,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurfaceVariant
              .withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(height / 2),
        ),
      ),
    );
  }
}
