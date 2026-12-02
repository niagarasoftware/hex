import 'package:flutter/material.dart';
import '../models/dealer.dart';
import '../models/product.dart';

class AvatarColorPair {
  final Color bg;
  final Color text;
  const AvatarColorPair(this.bg, this.text);
}

class DashboardTheme {
  static const Color background = Color(0xFFF4F6FB);
  static const Color panelBackground = Colors.white;

  // Colours
  static const Color primaryNavy = Color(0xFF042C53);
  static const Color blue = Color(0xFF185FA5);
  static const Color lightBlue = Color(0xFFB5D4F4);
  static const Color textDark = Color(0xFF042C53);
  static const Color muted = Color(0xFF888780);

  // Status Colours
  static const Color activeBg = Color(0xFFEAF3DE);
  static const Color activeText = Color(0xFF27500A);

  static const Color idleBg = Color(0xFFFAEEDA);
  static const Color idleText = Color(0xFF633806);

  static const Color newBg = Color(0xFFE6F1FB);
  static const Color newText = Color(0xFF0C447C);

  // Category Colours
  static const Color categoryControllers = Color(0xFF378ADD);
  static const Color categoryPump = Color(0xFF1D9E75);
  static const Color categorySensors = Color(0xFFEF9F27);
  static const Color categoryCommunication = Color(0xFF7F77DD);

  // Avatar Pastel Pairs
  static const List<AvatarColorPair> avatarPastels = [
    AvatarColorPair(Color(0xFFFAC775), Color(0xFF412402)),
    AvatarColorPair(Color(0xFF9FE1CB), Color(0xFF04342C)),
    AvatarColorPair(Color(0xFFAFA9EC), Color(0xFF26215C)),
    AvatarColorPair(Color(0xFFF5C4B3), Color(0xFF4A1B0C)),
    AvatarColorPair(Color(0xFFB5D4F4), Color(0xFF042C53)),
    AvatarColorPair(Color(0xFFC0DD97), Color(0xFF173404)),
    AvatarColorPair(Color(0xFFF4C0D1), Color(0xFF4B1528)),
  ];

  static AvatarColorPair getAvatarColor(String id) {
    final hash = id.hashCode.abs();
    return avatarPastels[hash % avatarPastels.length];
  }

  static Color getCategoryColor(ProductCategory category) {
    switch (category) {
      case ProductCategory.controllers:
        return categoryControllers;
      case ProductCategory.pump:
        return categoryPump;
      case ProductCategory.sensors:
        return categorySensors;
      case ProductCategory.communication:
        return categoryCommunication;
    }
  }

  static Color getStatusBg(DealerStatus status) {
    switch (status) {
      case DealerStatus.active:
        return activeBg;
      case DealerStatus.idle:
        return idleBg;
      case DealerStatus.newStatus:
        return newBg;
    }
  }

  static Color getStatusText(DealerStatus status) {
    switch (status) {
      case DealerStatus.active:
        return activeText;
      case DealerStatus.idle:
        return idleText;
      case DealerStatus.newStatus:
        return newText;
    }
  }

  static String getStatusLabel(DealerStatus status) {
    switch (status) {
      case DealerStatus.active:
        return 'Active';
      case DealerStatus.idle:
        return 'Idle';
      case DealerStatus.newStatus:
        return 'New';
    }
  }

  // Common Typography Styles (2 weights only: FontWeight.w400 & FontWeight.w500)
  static const TextStyle headerTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: textDark,
  );

  static const TextStyle headerSubtitle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: muted,
  );

  static const TextStyle bodyDark = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: textDark,
  );

  static const TextStyle bodyMuted = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: muted,
  );
}
