enum ProductCategory { controllers, pump, sensors, communication }

class Product {
  final String id;
  final String name;
  final ProductCategory category;
  final int sold2025;
  final int sold2026;
  final int stock;
  final int dealersSelling;
  final String? imageUrl;

  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.sold2025,
    required this.sold2026,
    required this.stock,
    required this.dealersSelling,
    this.imageUrl,
  });

  int get totalSold => sold2025 + sold2026;

  String get shortName {
    if (name.startsWith('ORO ')) {
      return name.substring(4);
    }
    return name;
  }

  String get categoryLabel {
    switch (category) {
      case ProductCategory.controllers:
        return 'Controllers';
      case ProductCategory.pump:
        return 'Pump';
      case ProductCategory.sensors:
        return 'Sensors';
      case ProductCategory.communication:
        return 'Communication';
    }
  }
}
