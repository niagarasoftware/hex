import 'package:flutter/material.dart';
import '../enums.dart';
import 'screen_helper.dart';

/// Centralized Manager for Mobile View and Responsive Layout Decisions
///
/// Use this manager to query screen states, dynamic padding, grid layout counts,
/// and mobile-specific UI decorations from a single place.
class MobileViewManager {
  // Mobile Breakpoint definitions
  static const double mobileWidthMax = 600.0;
  static const double tabletWidthMax = 1200.0;

  /// Check if the current screen width corresponds to a mobile (narrow) device
  static bool isMobile(BuildContext context) {
    return MediaQuery.of(context).size.width < mobileWidthMax;
  }

  /// Check if the current screen width corresponds to a tablet (middle) device
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= mobileWidthMax && width < tabletWidthMax;
  }

  /// Check if the current screen width corresponds to a desktop (wide) device
  static bool isDesktop(BuildContext context) {
    return MediaQuery.of(context).size.width >= tabletWidthMax;
  }

  /// Get current ScreenType (narrow, middle, wide)
  static ScreenType getScreenType(BuildContext context) {
    return ScreenHelper.getScreenType(MediaQuery.of(context).size.width);
  }

  /// Responsive padding for screens (compact on mobile, spacious on desktop)
  static EdgeInsets getResponsivePadding(BuildContext context) {
    if (isMobile(context)) {
      return const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0);
    } else if (isTablet(context)) {
      return const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0);
    } else {
      return const EdgeInsets.symmetric(horizontal: 32.0, vertical: 16.0);
    }
  }

  /// Responsive grid cross-axis count based on screen width
  static int getGridCrossAxisCount(
    BuildContext context, {
    int mobile = 1,
    int tablet = 2,
    int desktop = 4,
  }) {
    if (isMobile(context)) return mobile;
    if (isTablet(context)) return tablet;
    return desktop;
  }

  /// Constrained mobile content width
  static double getMobileContentWidth(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width > mobileWidthMax ? mobileWidthMax : width;
  }

  /// Unified mobile card decoration
  static BoxDecoration getMobileCardDecoration(
    BuildContext context, {
    Color? color,
    double borderRadius = 12.0,
    double elevation = 2.0,
  }) {
    final theme = Theme.of(context);
    return BoxDecoration(
      color: color ?? theme.cardColor,
      borderRadius: BorderRadius.circular(borderRadius),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.05 * elevation),
          blurRadius: elevation * 4,
          offset: Offset(0, elevation),
        ),
      ],
    );
  }
}

/// BuildContext extension helpers for concise responsive checks
extension BuildContextMobileExtension on BuildContext {
  bool get isMobileView => MobileViewManager.isMobile(this);
  bool get isTabletView => MobileViewManager.isTablet(this);
  bool get isDesktopView => MobileViewManager.isDesktop(this);
  ScreenType get currentScreenType => MobileViewManager.getScreenType(this);
  EdgeInsets get responsivePadding => MobileViewManager.getResponsivePadding(this);
}
