import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Serene Voyage card container with soft diffusion shadow,
/// subtle 1px border, generous border radius, and bouncy tactile spring feedback on tap.
class AppCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Gradient? gradient;
  final BorderSide? border;
  final double borderRadius;
  final List<BoxShadow>? customShadow;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.backgroundColor,
    this.gradient,
    this.border,
    this.borderRadius = 20,
    this.customShadow,
  });

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _scaleAnimation;

  @override
  void initState() {
    super.initState();
    if (widget.onTap != null) {
      _initController();
    }
  }

  void _initController() {
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      reverseDuration: const Duration(milliseconds: 200),
      lowerBound: 0.0,
      upperBound: 1.0,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.985).animate(
      CurvedAnimation(
        parent: _controller!,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutBack,
      ),
    );
  }

  @override
  void didUpdateWidget(AppCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // SingleTickerProviderStateMixin allows only one ticker per State, so the
    // controller is created lazily once and kept until dispose().
    if (widget.onTap != null && _controller == null) {
      _initController();
    } else if (widget.onTap == null) {
      _controller?.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardRadius = BorderRadius.circular(widget.borderRadius);

    final cardBorder = widget.border != null
        ? Border.fromBorderSide(widget.border!)
        : Border.all(
            color: isDark
                ? AppColors.cardHairlineDark
                : AppColors.borderSubtleLight,
            width: isDark ? 0.8 : 0.5,
          );

    final shadows =
        widget.customShadow ??
        [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.22)
                : const Color(0xFF785148).withValues(alpha: 0.025),
            blurRadius: 14,
            spreadRadius: 0,
            offset: const Offset(0, 3),
          ),
          if (!isDark)
            BoxShadow(
              color: const Color(0xFF785148).withValues(alpha: 0.012),
              blurRadius: 4,
              spreadRadius: 0,
              offset: const Offset(0, 1),
            ),
        ];

    Widget body = Container(
      padding: widget.padding ?? const EdgeInsets.all(18),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.gradient == null
            ? (widget.backgroundColor ??
                  theme.cardTheme.color ??
                  theme.colorScheme.surface)
            : null,
        gradient: widget.gradient,
        borderRadius: cardRadius,
        border: cardBorder,
      ),
      child: widget.child,
    );

    if (widget.onTap != null &&
        _scaleAnimation != null &&
        _controller != null) {
      return AnimatedBuilder(
        animation: _scaleAnimation!,
        builder: (context, child) {
          return Transform.scale(scale: _scaleAnimation!.value, child: child);
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: cardRadius,
            boxShadow: shadows,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: cardRadius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (highlighted) {
                if (highlighted) {
                  _controller?.forward();
                } else {
                  _controller?.reverse();
                }
              },
              splashColor: theme.colorScheme.primary.withValues(alpha: 0.08),
              highlightColor: theme.colorScheme.primary.withValues(alpha: 0.04),
              child: body,
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(borderRadius: cardRadius, boxShadow: shadows),
      child: body,
    );
  }
}
