import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../dealer_dashboard_view_model.dart';
import '../models/dashboard_product.dart';
import '../theme/dashboard_theme.dart';

class SalesGraphPanel extends StatefulWidget {
  final bool isNarrow;
  final ValueChanged<DashboardProduct>? onProductTap;

  const SalesGraphPanel({
    super.key,
    required this.isNarrow,
    this.onProductTap,
  });

  @override
  State<SalesGraphPanel> createState() => _SalesGraphPanelState();
}

class _SalesGraphPanelState extends State<SalesGraphPanel> {
  int? _selectedYear; // null means 'All'
  bool _showAllMobileProducts = false;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DealerDashboardViewModel>();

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
          _buildHeader(vm),
          const SizedBox(height: 12),
          _buildSummaryAndLegendRow(vm),
          const SizedBox(height: 12),
          if (widget.isNarrow)
            _buildChartArea(vm)
          else
            Expanded(
              child: SingleChildScrollView(
                child: _buildChartArea(vm),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(DealerDashboardViewModel vm) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sales', style: DashboardTheme.headerTitle),
            SizedBox(height: 2),
            Text('Devices sold by product', style: DashboardTheme.headerSubtitle),
          ],
        ),
        _buildSegmentedToggle(vm),
      ],
    );
  }

  Widget _buildSegmentedToggle(DealerDashboardViewModel vm) {
    final years = vm.availableYears;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: DashboardTheme.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildToggleOption(null, 'All'),
          for (final y in years) ...[
            const SizedBox(width: 2),
            _buildToggleOption(y, '$y'),
          ],
        ],
      ),
    );
  }

  Widget _buildToggleOption(int? year, String label) {
    final isSelected = _selectedYear == year;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedYear = year;
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? DashboardTheme.primaryNavy : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
            color: isSelected ? Colors.white : DashboardTheme.muted,
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryAndLegendRow(DealerDashboardViewModel vm) {
    int total = 0;
    String caption = '';

    final years = vm.availableYears;
    final year1 = years.isNotEmpty ? years.first : 2025;
    final year2 = years.length > 1 ? years.last : 2026;

    if (_selectedYear == null) {
      total = vm.actualTotalSales > 0
          ? vm.actualTotalSales
          : vm.products.fold(0, (sum, p) => sum + p.totalSold);
      caption = 'Total devices sold, $year1 and $year2';
    } else {
      total = vm.products.fold(0, (sum, p) => sum + (p.soldByYear[_selectedYear] ?? 0));
      caption = 'Devices sold in $_selectedYear';
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '$total',
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w500,
            color: DashboardTheme.textDark,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            caption,
            style: DashboardTheme.bodyMuted,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (_selectedYear == null) ...[
          const SizedBox(width: 8),
          _buildLegendItem(DashboardTheme.lightBlue, '$year1'),
          const SizedBox(width: 10),
          _buildLegendItem(DashboardTheme.blue, '$year2'),
        ],
      ],
    );
  }

  Widget _buildLegendItem(Color color, String year) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          year,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w400,
            color: DashboardTheme.muted,
          ),
        ),
      ],
    );
  }

  Widget _buildChartArea(DealerDashboardViewModel vm) {
    if (vm.isSalesLoading || vm.isProductsLoading) {
      return Container(
        height: 200,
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

    if (vm.salesError != null) {
      return Container(
        height: 180,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(vm.salesError!, style: DashboardTheme.bodyMuted),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => vm.loadSales(),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    }

    if (vm.products.isEmpty) {
      return Container(
        height: 180,
        alignment: Alignment.center,
        child: const Text('No products available.', style: DashboardTheme.bodyMuted),
      );
    }

    final sortedProducts = List<DashboardProduct>.from(vm.products);
    sortedProducts.sort((a, b) {
      if (_selectedYear == null) {
        return b.totalSold.compareTo(a.totalSold);
      } else {
        final valA = a.soldByYear[_selectedYear] ?? 0;
        final valB = b.soldByYear[_selectedYear] ?? 0;
        return valB.compareTo(valA);
      }
    });

    int maxVal = 1;
    for (final p in sortedProducts) {
      final val = _selectedYear == null ? p.totalSold : (p.soldByYear[_selectedYear] ?? 0);
      if (val > maxVal) maxVal = val;
    }

    List<DashboardProduct> displayProducts = sortedProducts;
    if (widget.isNarrow && !_showAllMobileProducts) {
      displayProducts = sortedProducts.take(6).toList();
    }

    return Column(
      children: [
        for (final product in displayProducts)
          _buildBarRow(product, maxVal, vm),
        if (widget.isNarrow && sortedProducts.length > 6) ...[
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () {
                setState(() {
                  _showAllMobileProducts = !_showAllMobileProducts;
                });
              },
              child: Text(
                _showAllMobileProducts
                    ? 'Show top 6 products'
                    : 'See all ${sortedProducts.length} products',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: DashboardTheme.blue,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBarRow(DashboardProduct product, int maxVal, DealerDashboardViewModel vm) {
    final years = vm.availableYears;
    final year1 = years.isNotEmpty ? years.first : 2025;
    final year2 = years.length > 1 ? years.last : 2026;

    final val1 = product.soldByYear[year1] ?? 0;
    final val2 = product.soldByYear[year2] ?? 0;

    int totalVal = 0;
    if (_selectedYear == null) {
      totalVal = product.totalSold;
    } else {
      totalVal = product.soldByYear[_selectedYear] ?? 0;
    }

    return InkWell(
      onTap: () {
        if (widget.onProductTap != null) {
          widget.onProductTap!(product);
        }
      },
      hoverColor: DashboardTheme.background,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            // Short name without "ORO ", 78px
            SizedBox(
              width: 78,
              child: Text(
                product.shortName,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w400,
                  color: DashboardTheme.textDark,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),

            // Bar Track #F4F6FB, radius 5, height 9
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final trackWidth = constraints.maxWidth;
                  final filledFraction = (totalVal / maxVal).clamp(0.0, 1.0);
                  final filledWidth = trackWidth * filledFraction;

                  return Container(
                    height: 9,
                    width: trackWidth,
                    decoration: BoxDecoration(
                      color: DashboardTheme.background,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: filledWidth,
                      height: 9,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _buildBarFill(val1, val2, totalVal, year1),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),

            // Value text
            SizedBox(
              width: 36,
              child: Text(
                '$totalVal',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: DashboardTheme.textDark,
                ),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBarFill(int val1, int val2, int totalVal, int year1) {
    if (_selectedYear == null) {
      if (totalVal == 0) return const SizedBox();
      if (val1 == 0) return Container(color: DashboardTheme.blue);
      if (val2 == 0) return Container(color: DashboardTheme.lightBlue);

      return Row(
        children: [
          Expanded(
            flex: val1,
            child: Container(color: DashboardTheme.lightBlue),
          ),
          Expanded(
            flex: val2,
            child: Container(color: DashboardTheme.blue),
          ),
        ],
      );
    } else if (_selectedYear == year1) {
      return Container(color: const Color(0xFF85B7EB));
    } else {
      return Container(color: DashboardTheme.blue);
    }
  }
}
