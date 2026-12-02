import 'package:flutter/material.dart';
import 'data/dashboard_repository.dart';
import 'models/dealer.dart';
import 'models/product.dart';
import 'theme/dashboard_theme.dart';
import 'widgets/dealer_panel.dart';
import 'widgets/product_row_panel.dart';
import 'widgets/sales_graph_panel.dart';

class DealerDashboardPage extends StatefulWidget {
  final DashboardRepository? repository;

  const DealerDashboardPage({
    super.key,
    this.repository,
  });

  @override
  State<DealerDashboardPage> createState() => _DealerDashboardPageState();
}

class _DealerDashboardPageState extends State<DealerDashboardPage> {
  late final DashboardRepository _repository;
  Product? _selectedProduct;
  int _activeTopTab = 0; // 0: Dashboard, 1: Inventory, 2: Stock
  final TextEditingController _topSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MockDashboardRepository();
  }

  @override
  void dispose() {
    _topSearchController.dispose();
    super.dispose();
  }

  void _handleDealerTap(Dealer dealer) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            dealer.name,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: DashboardTheme.textDark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('City: ${dealer.city}', style: DashboardTheme.bodyDark),
              const SizedBox(height: 4),
              Text('Mobile: +91 ${dealer.mobile}', style: DashboardTheme.bodyMuted),
              const SizedBox(height: 4),
              Text('Email: ${dealer.email}', style: DashboardTheme.bodyMuted),
              const SizedBox(height: 4),
              Text('Devices Sold: ${dealer.devicesSold}', style: DashboardTheme.bodyDark),
              const SizedBox(height: 4),
              Text('Status: ${DashboardTheme.getStatusLabel(dealer.status)}', style: DashboardTheme.bodyDark),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  void _handleAddDealerTap() {
    final nameController = TextEditingController();
    final mobileController = TextEditingController();
    final cityController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Add New Dealer',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: DashboardTheme.textDark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Dealer Name', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: mobileController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Mobile Number', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cityController,
                decoration: const InputDecoration(labelText: 'City', border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Dealer "${nameController.text}" added.')),
                );
              },
              style: FilledButton.styleFrom(backgroundColor: DashboardTheme.primaryNavy),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DashboardTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopAppBar(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 900;

                    if (isWide) {
                      // Wide screen: Single screen viewport without long scrolling
                      return Column(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  flex: 115,
                                  child: DealerPanel(
                                    repository: _repository,
                                    onDealerTap: _handleDealerTap,
                                    onAddDealerTap: _handleAddDealerTap,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 100,
                                  child: SalesGraphPanel(
                                    repository: _repository,
                                    onProductTap: (product) {
                                      setState(() {
                                        _selectedProduct = product;
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          ProductRowPanel(
                            repository: _repository,
                            selectedProduct: _selectedProduct,
                            onProductSelected: (product) {
                              setState(() {
                                _selectedProduct = product;
                              });
                            },
                          ),
                        ],
                      );
                    }

                    // Narrow screen (< 900px): Stack Dealers -> Sales -> Products
                    return SingleChildScrollView(
                      child: Column(
                        children: [
                          DealerPanel(
                            repository: _repository,
                            onDealerTap: _handleDealerTap,
                            onAddDealerTap: _handleAddDealerTap,
                          ),
                          const SizedBox(height: 12),
                          SalesGraphPanel(
                            repository: _repository,
                            onProductTap: (product) {
                              setState(() {
                                _selectedProduct = product;
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          ProductRowPanel(
                            repository: _repository,
                            selectedProduct: _selectedProduct,
                            onProductSelected: (product) {
                              setState(() {
                                _selectedProduct = product;
                              });
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopAppBar() {
    return Container(
      height: 52,
      color: DashboardTheme.primaryNavy,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          // Logo / Brand
          const Row(
            children: [
              Icon(Icons.water_drop, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Text(
                'ORO ADMIN',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(width: 24),

          // Tabs: Dashboard | Inventory | Stock
          _buildTopTab('Dashboard', 0),
          _buildTopTab('Inventory', 1),
          _buildTopTab('Stock', 2),

          const Spacer(),

          // Customer Search Box
          Container(
            width: 220,
            height: 32,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                const Icon(Icons.search, size: 16, color: Colors.white70),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _topSearchController,
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                    decoration: const InputDecoration(
                      hintText: 'Search customer...',
                      hintStyle: TextStyle(fontSize: 11.5, color: Colors.white60),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),

          // User Menu
          PopupMenuButton<String>(
            tooltip: 'User menu',
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: DashboardTheme.blue,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'AD',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Admin',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
                const Icon(Icons.arrow_drop_down, color: Colors.white70, size: 18),
              ],
            ),
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'profile', child: Text('Profile')),
              const PopupMenuItem(value: 'settings', child: Text('Settings')),
              const PopupMenuItem(value: 'logout', child: Text('Logout')),
            ],
            onSelected: (value) {
              if (value == 'logout') {
                Navigator.maybePop(context);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTopTab(String label, int index) {
    final isSelected = _activeTopTab == index;

    return InkWell(
      onTap: () {
        setState(() {
          _activeTopTab = index;
        });
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          border: isSelected
              ? const Border(
                  bottom: BorderSide(color: DashboardTheme.lightBlue, width: 2),
                )
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: isSelected ? Colors.white : Colors.white70,
          ),
        ),
      ),
    );
  }
}
