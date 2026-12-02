enum ProductCategory { controllers, pump, sensors, communication, unknown }

class DashboardProduct {
  final String id;
  final String name;
  final ProductCategory category;
  final String categoryName;
  final Map<int, int> soldByYear; // e.g. {2025: 429, 2026: 1130}
  final int stock;
  final int dealersSelling;
  final String? imageUrl;

  const DashboardProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.categoryName,
    required this.soldByYear,
    required this.stock,
    required this.dealersSelling,
    this.imageUrl,
  });

  int get totalSold {
    return soldByYear.values.fold(0, (sum, val) => sum + val);
  }

  String get shortName {
    if (name.toUpperCase().startsWith('ORO ')) {
      return name.substring(4);
    }
    return name;
  }

  static ProductCategory parseCategory(String catStr) {
    final lower = catStr.toLowerCase();
    if (lower.contains('controller')) {
      return ProductCategory.controllers;
    } else if (lower.contains('pump')) {
      return ProductCategory.pump;
    } else if (lower.contains('sensor')) {
      return ProductCategory.sensors;
    } else if (lower.contains('communication') || lower.contains('rtu')) {
      return ProductCategory.communication;
    }
    return ProductCategory.unknown;
  }
}
