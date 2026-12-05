import 'dart:async';
import 'package:flutter/material.dart';
import '../data/dashboard_repository.dart';
import '../models/product.dart';
import '../theme/dashboard_theme.dart';

class ProductRowPanel extends StatefulWidget {
  final DashboardRepository repository;
  final Product? selectedProduct;
  final ValueChanged<Product?>? onProductSelected;

  const ProductRowPanel({
    super.key,
    required this.repository,
    this.selectedProduct,
    this.onProductSelected,
  });

  @override
  State<ProductRowPanel> createState() => _ProductRowPanelState();
}

class _ProductRowPanelState extends State<ProductRowPanel> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Product> _allProducts = [];
  ProductCategory? _selectedCategory;

  final ScrollController _scrollController = ScrollController();
  Timer? _autoScrollTimer;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _stopAutoScroll();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await widget.repository.fetchProducts();
      if (!mounted) return;
      setState(() {
        _allProducts = list;
        _isLoading = false;
      });
      _resetAutoScroll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load products.';
        _isLoading = false;
      });
    }
  }

  List<Product> get _filteredProducts {
    if (_selectedCategory == null) {
      return _allProducts;
    }
    return _allProducts.where((p) => p.category == _selectedCategory).toList();
  }

  void _resetAutoScroll() {
    _stopAutoScroll();
    final items = _filteredProducts;
    if (items.length <= 4) return;

    // Start auto-scroll timer: move 1px every 30ms
    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (!mounted) return;
      if (_isHovered || widget.selectedProduct != null) return;
      if (!_scrollController.hasClients) return;

      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.offset;

      if (maxScroll <= 0) return;

      if (currentScroll >= maxScroll - 2) {
        // Seamless jump back to half for infinite loop
        _scrollController.jumpTo(maxScroll / 2);
      } else {
        _scrollController.jumpTo(currentScroll + 1);
      }
    });
  }

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;
  }

  void _scrollBy(double offset) {
    if (!_scrollController.hasClients) return;
    final newOffset = (_scrollController.offset + offset).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      newOffset,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  void _selectCategory(ProductCategory? category) {
    setState(() {
      _selectedCategory = category;
    });
    _resetAutoScroll();
  }

  void _selectProduct(Product? product) {
    if (widget.onProductSelected != null) {
      if (widget.selectedProduct?.id == product?.id) {
        widget.onProductSelected!(null);
      } else {
        widget.onProductSelected!(product);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DashboardTheme.panelBackground,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildHeader(),
          const SizedBox(height: 10),
          _buildContentArea(),
          if (widget.selectedProduct != null) ...[
            const SizedBox(height: 12),
            _buildDetailStrip(widget.selectedProduct!),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final filteredCount = _filteredProducts.length;
    final isAutoScrolling = filteredCount > 4 && widget.selectedProduct == null && !_isHovered;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Text('Products', style: DashboardTheme.headerTitle),
            const SizedBox(width: 8),
            Text(
              '$filteredCount products${isAutoScrolling ? ' · auto scrolling' : ''}',
              style: DashboardTheme.headerSubtitle,
            ),
          ],
        ),
        Row(
          children: [
            _buildCategoryChips(),
            const SizedBox(width: 12),
            _buildArrowButtons(),
          ],
        ),
      ],
    );
  }

  Widget _buildCategoryChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildCategoryChip(label: 'All', category: null),
          const SizedBox(width: 6),
          _buildCategoryChip(label: 'Controllers', category: ProductCategory.controllers),
          const SizedBox(width: 6),
          _buildCategoryChip(label: 'Pump', category: ProductCategory.pump),
          const SizedBox(width: 6),
          _buildCategoryChip(label: 'Sensors', category: ProductCategory.sensors),
          const SizedBox(width: 6),
          _buildCategoryChip(label: 'Communication', category: ProductCategory.communication),
        ],
      ),
    );
  }

  Widget _buildCategoryChip({required String label, required ProductCategory? category}) {
    final isSelected = _selectedCategory == category;

    return InkWell(
      onTap: () => _selectCategory(category),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? DashboardTheme.primaryNavy : DashboardTheme.background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: isSelected ? Colors.white : DashboardTheme.muted,
          ),
        ),
      ),
    );
  }

  Widget _buildArrowButtons() {
    return Row(
      children: [
        InkWell(
          onTap: () => _scrollBy(-146.0),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: DashboardTheme.background,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.chevron_left, size: 18, color: DashboardTheme.textDark),
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: () => _scrollBy(146.0),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: DashboardTheme.background,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.chevron_right, size: 18, color: DashboardTheme.textDark),
          ),
        ),
      ],
    );
  }

  Widget _buildContentArea() {
    if (_isLoading) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            valueColor: AlwaysStoppedAnimation<Color>(DashboardTheme.primaryNavy),
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, style: DashboardTheme.bodyMuted),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: _loadData,
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    }

    final items = _filteredProducts;
    if (items.isEmpty) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        child: const Text('No products match this category.', style: DashboardTheme.bodyMuted),
      );
    }

    // Duplicate list if items > 4 for seamless looping
    final displayItems = items.length > 4 ? [...items, ...items] : items;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: SizedBox(
        height: 110,
        child: ListView.builder(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: displayItems.length,
          itemBuilder: (context, index) {
            final product = displayItems[index];
            return Padding(
              padding: const EdgeInsets.only(right: 10),
              child: _buildProductCard(product),
            );
          },
        ),
      ),
    );
  }

  Widget _buildProductCard(Product product) {
    final isSelected = widget.selectedProduct?.id == product.id;
    final catColor = DashboardTheme.getCategoryColor(product.category);

    return InkWell(
      onTap: () => _selectProduct(product),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 136,
        height: 110,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : DashboardTheme.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? DashboardTheme.blue : Colors.transparent,
            width: isSelected ? 2 : 0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 36px rounded square icon in category colour
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: catColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _getCategoryIcon(product.category),
                    size: 20,
                    color: Colors.white,
                  ),
                ),
                if (isSelected)
                  const Icon(Icons.check_circle, size: 16, color: DashboardTheme.blue),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: DashboardTheme.textDark,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                Text(
                  product.categoryLabel,
                  style: DashboardTheme.bodyMuted,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${product.totalSold} sold',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: DashboardTheme.blue,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  IconData _getCategoryIcon(ProductCategory category) {
    switch (category) {
      case ProductCategory.controllers:
        return Icons.memory;
      case ProductCategory.pump:
        return Icons.water_drop;
      case ProductCategory.sensors:
        return Icons.sensors;
      case ProductCategory.communication:
        return Icons.cell_tower;
    }
  }

  Widget _buildDetailStrip(Product product) {
    final catColor = DashboardTheme.getCategoryColor(product.category);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: DashboardTheme.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DashboardTheme.lightBlue, width: 1),
      ),
      child: Row(
        children: [
          // 40px icon
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: catColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _getCategoryIcon(product.category),
              size: 22,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),

          // Name & Category
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  product.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: DashboardTheme.textDark,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  product.categoryLabel,
                  style: DashboardTheme.bodyMuted,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Sold | Stock | Dealers selling
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStripStat('Sold', '${product.totalSold}'),
                _buildStripStat('Stock', '${product.stock}'),
                _buildStripStat('Dealers selling', '${product.dealersSelling}'),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Mini 2025 vs 2026 bars with values
          _buildMiniYearComparison(product),
          const SizedBox(width: 12),

          // Assign stock button
          OutlinedButton(
            onPressed: () => _showAssignStockDialog(product),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              side: const BorderSide(color: DashboardTheme.primaryNavy),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text(
              'Assign stock',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: DashboardTheme.primaryNavy,
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Close X button
          IconButton(
            icon: const Icon(Icons.close, size: 18, color: DashboardTheme.muted),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => _selectProduct(null),
          ),
        ],
      ),
    );
  }

  Widget _buildStripStat(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: DashboardTheme.textDark,
          ),
        ),
        Text(label, style: DashboardTheme.bodyMuted),
      ],
    );
  }

  Widget _buildMiniYearComparison(Product product) {
    final maxVal = product.sold2025 > product.sold2026 ? product.sold2025 : product.sold2026;
    final maxSafe = maxVal > 0 ? maxVal : 1;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildMiniBar('2025', product.sold2025, maxSafe, DashboardTheme.lightBlue),
        const SizedBox(width: 10),
        _buildMiniBar('2026', product.sold2026, maxSafe, DashboardTheme.blue),
      ],
    );
  }

  Widget _buildMiniBar(String label, int value, int maxValue, Color color) {
    final heightFraction = (value / maxValue).clamp(0.1, 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$value', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: DashboardTheme.textDark)),
        const SizedBox(height: 2),
        Container(
          width: 8,
          height: 22,
          decoration: BoxDecoration(
            color: DashboardTheme.background,
            borderRadius: BorderRadius.circular(4),
          ),
          alignment: Alignment.bottomCenter,
          child: Container(
            width: 8,
            height: 22 * heightFraction,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 9.5, color: DashboardTheme.muted)),
      ],
    );
  }

  void _showAssignStockDialog(Product product) {
    final textController = TextEditingController(text: '100');

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            'Assign Stock: ${product.name}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: DashboardTheme.textDark),
          ),
          content: TextField(
            controller: textController,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Quantity to add',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final qty = int.tryParse(textController.text) ?? 0;
                if (qty > 0) {
                  await widget.repository.assignStock(product.id, qty);
                  if (mounted) {
                    Navigator.pop(context);
                    _loadData();
                  }
                }
              },
              style: FilledButton.styleFrom(backgroundColor: DashboardTheme.primaryNavy),
              child: const Text('Assign'),
            ),
          ],
        );
      },
    );
  }
}
