import 'package:flutter/material.dart';

/// Centralized Mobile Layout Wrapper
///
/// This widget acts as the single management container for mobile views across the app.
/// It automatically handles:
/// - Screen width constraints (capping maximum width for mobile UI consistency on larger displays)
/// - Safe area insets (notches, status bars, gesture bars)
/// - Pixel overflow protection via auto-scrolling
/// - Standard mobile padding and background styling
class MobileLayoutWrapper extends StatelessWidget {
  final Widget child;
  final bool enableSafeArea;
  final bool enableAutoScroll;
  final double maxMobileWidth;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;

  const MobileLayoutWrapper({
    super.key,
    required this.child,
    this.enableSafeArea = true,
    this.enableAutoScroll = false,
    this.maxMobileWidth = 600.0,
    this.padding,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (enableAutoScroll) {
      content = SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: content,
      );
    }

    if (enableSafeArea) {
      content = SafeArea(child: content);
    }

    return Container(
      color: backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxMobileWidth),
        child: content,
      ),
    );
  }
}
