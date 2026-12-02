import 'dart:async';
import 'dart:math';
import '../models/dealer.dart';
import '../models/product.dart';

abstract class DashboardRepository {
  Future<List<Dealer>> fetchDealers({
    String? query,
    DealerStatus? filterStatus,
    String? sortBy,
    int page = 1,
    int pageSize = 20,
  });

  Future<int> fetchTotalDealersCount();

  Future<Map<DealerStatus, int>> fetchDealerStatusCounts();

  Future<List<Product>> fetchProducts({ProductCategory? category});

  Future<void> assignStock(String productId, int quantity);
}

class MockDashboardRepository implements DashboardRepository {
  late final List<Product> _products;
  late final List<Dealer> _dealers;

  MockDashboardRepository() {
    _initProducts();
    _initDealers();
  }

  void _initProducts() {
    _products = const [
      Product(
        id: 'p1',
        name: 'ORO PUMP',
        category: ProductCategory.pump,
        sold2025: 429,
        sold2026: 1130,
        stock: 850,
        dealersSelling: 98,
      ),
      Product(
        id: 'p2',
        name: 'ORO GEM',
        category: ProductCategory.controllers,
        sold2025: 285,
        sold2026: 730,
        stock: 420,
        dealersSelling: 85,
      ),
      Product(
        id: 'p3',
        name: 'ORO SMART+',
        category: ProductCategory.controllers,
        sold2025: 282,
        sold2026: 644,
        stock: 310,
        dealersSelling: 74,
      ),
      Product(
        id: 'p4',
        name: 'ORO RTU',
        category: ProductCategory.communication,
        sold2025: 159,
        sold2026: 240,
        stock: 180,
        dealersSelling: 52,
      ),
      Product(
        id: 'p5',
        name: 'ORO RTU+',
        category: ProductCategory.communication,
        sold2025: 43,
        sold2026: 160,
        stock: 95,
        dealersSelling: 38,
      ),
      Product(
        id: 'p6',
        name: 'ORO LEVEL',
        category: ProductCategory.sensors,
        sold2025: 37,
        sold2026: 137,
        stock: 210,
        dealersSelling: 45,
      ),
      Product(
        id: 'p7',
        name: 'ORO SMART',
        category: ProductCategory.controllers,
        sold2025: 80,
        sold2026: 100,
        stock: 150,
        dealersSelling: 40,
      ),
      Product(
        id: 'p8',
        name: 'ORO SENSE',
        category: ProductCategory.sensors,
        sold2025: 24,
        sold2026: 37,
        stock: 80,
        dealersSelling: 28,
      ),
      Product(
        id: 'p9',
        name: 'ORO EXTEND',
        category: ProductCategory.communication,
        sold2025: 11,
        sold2026: 23,
        stock: 65,
        dealersSelling: 19,
      ),
      Product(
        id: 'p10',
        name: 'ORO WEATHER',
        category: ProductCategory.sensors,
        sold2025: 12,
        sold2026: 20,
        stock: 45,
        dealersSelling: 15,
      ),
      Product(
        id: 'p11',
        name: 'ORO GEM PRO',
        category: ProductCategory.controllers,
        sold2025: 2,
        sold2026: 16,
        stock: 30,
        dealersSelling: 8,
      ),
      Product(
        id: 'p12',
        name: 'ORO OMS RTU',
        category: ProductCategory.communication,
        sold2025: 0,
        sold2026: 4,
        stock: 15,
        dealersSelling: 3,
      ),
    ];
  }

  void _initDealers() {
    final cities = [
      'Salem',
      'Coimbatore',
      'Madurai',
      'Erode',
      'Trichy',
      'Tirupur',
      'Chennai',
      'Namakkal',
      'Karur',
      'Dindigul',
    ];

    final firstNames = [
      'Karthik',
      'Senthil',
      'Murugan',
      'Arun',
      'Vijay',
      'Ramesh',
      'Prakash',
      'Suresh',
      'Ganesh',
      'Dinesh',
      'Anand',
      'Mani',
      'Saravanan',
      'Venkatesh',
      'Rajesh',
      'Prabhu',
      'Balaji',
      'Selvam',
      'Mohan',
      'Nandhakumar',
      'Vignesh',
      'Shanmugam',
      'Raja',
      'Ashok',
      'Gokul',
    ];

    final lastNames = [
      'Kumar',
      'Rajan',
      'Traders',
      'Agro Services',
      'Irrigation',
      'Agri Tech',
      'Agencies',
      'Enterprise',
      'Controls',
      'Solutions',
      'Drip Systems',
      'Pumps & Pipes',
      'Store',
    ];

    final now = DateTime.now();
    final random = Random(42);

    _dealers = List.generate(150, (i) {
      final firstName = firstNames[i % firstNames.length];
      final lastName = lastNames[(i * 3) % lastNames.length];
      final name = '$firstName $lastName';
      final city = cities[i % cities.length];
      final mobile = '9${random.nextInt(900000009) + 100000000}';
      final email = '${firstName.toLowerCase()}${i + 1}@agrimail.com';
      final devicesSold = random.nextInt(120) + 1;

      // Generate date ranges to produce Active, Idle (>30 days), and New (this month)
      DateTime joinedDate;
      DateTime lastSaleDate;

      final type = i % 10;
      if (type == 0 || type == 1) {
        // New this month
        joinedDate = DateTime(now.year, now.month, max(1, now.day - (i % 15)));
        lastSaleDate = joinedDate.add(Duration(days: random.nextInt(3)));
      } else if (type == 2 || type == 3 || type == 4) {
        // Idle (> 30 days)
        joinedDate = DateTime(now.year - 1, (i % 12) + 1, 10);
        lastSaleDate = now.subtract(Duration(days: 35 + (i * 2)));
      } else {
        // Active (sale within last 30 days)
        joinedDate = DateTime(now.year - (i % 2), max(1, (now.month - 2) % 12 + 1), 15);
        lastSaleDate = now.subtract(Duration(days: random.nextInt(25) + 1));
      }

      return Dealer(
        id: 'd_${i + 1}',
        name: name,
        mobile: mobile,
        email: email,
        city: city,
        devicesSold: devicesSold,
        lastSaleDate: lastSaleDate,
        joinedDate: joinedDate,
      );
    });
  }

  @override
  Future<List<Dealer>> fetchDealers({
    String? query,
    DealerStatus? filterStatus,
    String? sortBy,
    int page = 1,
    int pageSize = 20,
  }) async {
    // Simulate slight network delay
    await Future.delayed(const Duration(milliseconds: 250));

    var filtered = _dealers.where((d) {
      if (filterStatus != null && d.status != filterStatus) {
        return false;
      }
      if (query != null && query.trim().isNotEmpty) {
        final q = query.trim().toLowerCase();
        final matchName = d.name.toLowerCase().contains(q);
        final matchMobile = d.mobile.contains(q);
        final matchCity = d.city.toLowerCase().contains(q);
        if (!matchName && !matchMobile && !matchCity) {
          return false;
        }
      }
      return true;
    }).toList();

    // Sort
    if (sortBy == 'Most sales') {
      filtered.sort((a, b) => b.devicesSold.compareTo(a.devicesSold));
    } else if (sortBy == 'A–Z') {
      filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    } else if (sortBy == 'Recent') {
      filtered.sort((a, b) => b.joinedDate.compareTo(a.joinedDate));
    } else {
      // Default: Most sales
      filtered.sort((a, b) => b.devicesSold.compareTo(a.devicesSold));
    }

    final startIndex = (page - 1) * pageSize;
    if (startIndex >= filtered.length) {
      return [];
    }
    final endIndex = min(startIndex + pageSize, filtered.length);
    return filtered.sublist(startIndex, endIndex);
  }

  @override
  Future<int> fetchTotalDealersCount() async {
    return _dealers.length;
  }

  @override
  Future<Map<DealerStatus, int>> fetchDealerStatusCounts() async {
    int active = 0;
    int idle = 0;
    int newCount = 0;

    for (final d in _dealers) {
      switch (d.status) {
        case DealerStatus.active:
          active++;
          break;
        case DealerStatus.idle:
          idle++;
          break;
        case DealerStatus.newStatus:
          newCount++;
          break;
      }
    }

    return {
      DealerStatus.active: active,
      DealerStatus.idle: idle,
      DealerStatus.newStatus: newCount,
    };
  }

  @override
  Future<List<Product>> fetchProducts({ProductCategory? category}) async {
    await Future.delayed(const Duration(milliseconds: 200));

    if (category == null) {
      return List.from(_products);
    }
    return _products.where((p) => p.category == category).toList();
  }

  @override
  Future<void> assignStock(String productId, int quantity) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final index = _products.indexWhere((p) => p.id == productId);
    if (index != -1) {
      final old = _products[index];
      _products[index] = Product(
        id: old.id,
        name: old.name,
        category: old.category,
        sold2025: old.sold2025,
        sold2026: old.sold2026,
        stock: old.stock + quantity,
        dealersSelling: old.dealersSelling,
        imageUrl: old.imageUrl,
      );
    }
  }
}
