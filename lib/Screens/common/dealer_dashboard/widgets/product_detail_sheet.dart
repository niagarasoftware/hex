import 'package:flutter/material.dart';
import '../dealer_dashboard_view_model.dart';
import '../models/dashboard_product.dart';
import '../theme/dashboard_theme.dart';

class ProductDetailSheet extends StatelessWidget {
  final DashboardProduct product;
  final DealerDashboardViewModel viewModel;

  const ProductDetailSheet({
    super.key,
    required this.product,
    required this.viewModel,
  });

  static void show(
    BuildContext context,
    DashboardProduct product,
    DealerDashboardViewModel viewModel,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductDetailSheet(
        product: product,
        viewModel: viewModel,
      ),
    );
  }

  void _showAssignStockDialog(BuildContext context) {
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
                  await viewModel.assignStock(product.id, qty);
                  if (context.mounted) {
                    Navigator.pop(dialogCtx);
                    Navigator.pop(context); // Close bottom sheet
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

  @override
  Widget build(BuildContext context) {
    final catColor = DashboardTheme.getCategoryColor(product.category);

    return Container(
      decoration: const BoxDecoration(
        color: DashboardTheme.panelBackground,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.all(20),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Bar: Drag handle + Close X
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: DashboardTheme.muted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20, color: DashboardTheme.muted),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Product Header: 40px Icon + Name & Category
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: catColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _getCategoryIcon(product.category),
                    size: 24,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: DashboardTheme.textDark,
                        ),
                      ),
                      Text(
                        product.categoryName,
                        style: DashboardTheme.bodyMuted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Stats Row: Sold | Stock | Dealers selling
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DashboardTheme.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStat('Sold', '${product.totalSold}'),
                  _buildStat('Stock', '${product.stock}'),
                  _buildStat('Dealers selling', '${product.dealersSelling}'),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Yearly sales breakdown
            if (product.soldByYear.isNotEmpty) ...[
              const Text('Sales by year', style: DashboardTheme.bodyMuted),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final entry in product.soldByYear.entries) ...[
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: DashboardTheme.background,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${entry.key}', style: DashboardTheme.bodyMuted),
                            Text(
                              '${entry.value} sold',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: DashboardTheme.textDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 20),
            ],

            // Assign Stock Button
            SizedBox(
              width: double.infinity,
              height: 42,
              child: OutlinedButton(
                onPressed: () => _showAssignStockDialog(context),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: DashboardTheme.primaryNavy),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text(
                  'Assign stock',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: DashboardTheme.primaryNavy,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStat(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: DashboardTheme.textDark,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: DashboardTheme.bodyMuted),
      ],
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
}
