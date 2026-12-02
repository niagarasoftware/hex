import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../dealer_dashboard_view_model.dart';
import '../models/dashboard_product.dart';
import '../theme/dashboard_theme.dart';
import 'product_detail_sheet.dart';

class ProductRowPanel extends StatefulWidget {
  final bool isNarrow;
  final DashboardProduct? selectedProduct;
  final ValueChanged<DashboardProduct?>? onProductSelected;

  const ProductRowPanel({
    super.key,
    required this.isNarrow,
    this.selectedProduct,
    this.onProductSelected,
  });

  @override
  State<ProductRowPanel> createState() => _ProductRowPanelState();
}

class _ProductRowPanelState extends State<ProductRowPanel> {
  ProductCategory? _selectedCategory;
  final ScrollController _scrollController = ScrollController();
  Timer? _autoScrollTimer;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _startAutoScroll();
  }

  @override
  void dispose() {
    _stopAutoScroll();
    _scrollController.dispose();
    super.dispose();
  }

  void _startAutoScroll() {
    _stopAutoScroll();

    _autoScrollTimer = Timer.periodic(const Duration(milliseconds: 30), (timer) {
      if (!mounted) return;
      if (_isHovered || widget.selectedProduct != null) return;
      if (!_scrollController.hasClients) return;

      final maxScroll = _scrollController.position.maxScrollExtent;
      final currentScroll = _scrollController.offset;

      if (maxScroll <= 0) return;

      if (currentScroll >= maxScroll - 2) {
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

  void _selectProduct(DashboardProduct product, DealerDashboardViewModel vm) {
    if (widget.isNarrow) {
      ProductDetailSheet.show(context, product, vm);
    } else {
      if (widget.onProductSelected != null) {
        if (widget.selectedProduct?.id == product.id) {
          widget.onProductSelected!(null);
        } else {
          widget.onProductSelected!(product);
        }
      }
    }
  }

  List<DashboardProduct> _getFilteredProducts(DealerDashboardViewModel vm) {
    if (_selectedCategory == null) {
      return vm.products;
    }
    return vm.products.where((p) => p.category == _selectedCategory).toList();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DealerDashboardViewModel>();
    final filtered = _getFilteredProducts(vm);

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
          _buildHeader(vm, filtered.length),
          const SizedBox(height: 10),
          _buildContentArea(vm, filtered),
          if (!widget.isNarrow && widget.selectedProduct != null) ...[
            const SizedBox(height: 12),
            _buildDetailStrip(widget.selectedProduct!, vm),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(DealerDashboardViewModel vm, int filteredCount) {
    final isAutoScrolling = filteredCount > (widget.isNarrow ? 2 : 4) &&
        widget.selectedProduct == null &&
        !_isHovered;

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
            if (!widget.isNarrow) ...[
              const SizedBox(width: 12),
              _buildArrowButtons(),
            ],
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
      onTap: () {
        setState(() {
          _selectedCategory = category;
        });
      },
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

  Widget _buildContentArea(DealerDashboardViewModel vm, List<DashboardProduct> filteredItems) {
    if (vm.isProductsLoading) {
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

    if (vm.productsError != null) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(vm.productsError!, style: DashboardTheme.bodyMuted),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () => vm.loadProducts(),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    }

    if (filteredItems.isEmpty) {
      return Container(
        height: 110,
        alignment: Alignment.center,
        child: const Text('No products match this category.', style: DashboardTheme.bodyMuted),
      );
    }

    final threshold = widget.isNarrow ? 2 : 4;
    final displayItems = filteredItems.length > threshold ? [...filteredItems, ...filteredItems] : filteredItems;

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
              child: _buildProductCard(product, vm),
            );
          },
        ),
      ),
    );
  }

  Widget _buildProductCard(DashboardProduct product, DealerDashboardViewModel vm) {
    final isSelected = widget.selectedProduct?.id == product.id;
    final catColor = DashboardTheme.getCategoryColor(product.category);

    return InkWell(
      onTap: () => _selectProduct(product, vm),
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
                  product.categoryName,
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
      case ProductCategory.unknown:
        return Icons.widgets;
    }
  }

  Widget _buildDetailStrip(DashboardProduct product, DealerDashboardViewModel vm) {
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
                  product.categoryName,
                  style: DashboardTheme.bodyMuted,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),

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

          _buildMiniYearComparison(product, vm),
          const SizedBox(width: 12),

          OutlinedButton(
            onPressed: () => _showAssignStockDialog(context, product, vm),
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

          IconButton(
            icon: const Icon(Icons.close, size: 18, color: DashboardTheme.muted),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () {
              if (widget.onProductSelected != null) {
                widget.onProductSelected!(null);
              }
            },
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

  Widget _buildMiniYearComparison(DashboardProduct product, DealerDashboardViewModel vm) {
    final years = vm.availableYears;
    final year1 = years.isNotEmpty ? years.first : 2025;
    final year2 = years.length > 1 ? years.last : 2026;

    final val1 = product.soldByYear[year1] ?? 0;
    final val2 = product.soldByYear[year2] ?? 0;

    final maxVal = val1 > val2 ? val1 : val2;
    final maxSafe = maxVal > 0 ? maxVal : 1;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildMiniBar('$year1', val1, maxSafe, DashboardTheme.lightBlue),
        const SizedBox(width: 10),
        _buildMiniBar('$year2', val2, maxSafe, DashboardTheme.blue),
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

  void _showAssignStockDialog(BuildContext context, DashboardProduct product, DealerDashboardViewModel vm) {
    final textController = TextEditingController(text: '100');

    showDialog(
      context: context,
      builder: (dialogCtx) {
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
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final qty = int.tryParse(textController.text) ?? 0;
                if (qty > 0) {
                  await vm.assignStock(product.id, qty);
                  if (context.mounted) {
                    Navigator.pop(dialogCtx);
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
