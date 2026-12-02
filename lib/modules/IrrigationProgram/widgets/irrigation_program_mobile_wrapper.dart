import 'package:flutter/material.dart';

/// Mobile View Manager and Responsive Helper for Irrigation Program Module
class IrrigationProgramMobileWrapper extends StatelessWidget {
  final Widget child;
  final bool enableAutoScroll;
  final EdgeInsetsGeometry? padding;
  final double maxMobileWidth;

  const IrrigationProgramMobileWrapper({
    super.key,
    required this.child,
    this.enableAutoScroll = false,
    this.padding,
    this.maxMobileWidth = 600.0,
  });

  /// Utility method to check if device is in mobile width range
  static bool isMobile(BuildContext context) {
    return MediaQuery.of(context).size.width < 600.0;
  }

  /// Utility method to check if device is in tablet width range
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= 600.0 && width < 950.0;
  }

  /// Responsive padding helper
  static EdgeInsets getResponsivePadding(BuildContext context) {
    if (isMobile(context)) {
      return const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0);
    } else if (isTablet(context)) {
      return const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0);
    } else {
      return const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;

    if (enableAutoScroll && isMobile(context)) {
      content = SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: content,
      );
    }

    return SafeArea(
      top: false,
      bottom: true,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isMobile(context) ? maxMobileWidth : double.infinity,
          ),
          child: content,
        ),
      ),
    );
  }
}
