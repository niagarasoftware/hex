import 'package:flutter/material.dart';
import '../data/dashboard_repository.dart';
import '../models/product.dart';
import '../theme/dashboard_theme.dart';

enum SalesYearFilter { all, y2025, y2026 }

class SalesGraphPanel extends StatefulWidget {
  final DashboardRepository repository;
  final ValueChanged<Product>? onProductTap;

  const SalesGraphPanel({
    super.key,
    required this.repository,
    this.onProductTap,
  });

  @override
  State<SalesGraphPanel> createState() => _SalesGraphPanelState();
}

class _SalesGraphPanelState extends State<SalesGraphPanel> {
  bool _isLoading = true;
  String? _errorMessage;
  List<Product> _products = [];
  SalesYearFilter _selectedYearFilter = SalesYearFilter.all;

  @override
  void initState() {
    super.initState();
    _loadData();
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
        _products = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load sales data.';
        _isLoading = false;
      });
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
          const SizedBox(height: 12),
          _buildSummaryAndLegendRow(),
          const SizedBox(height: 12),
          _buildChartArea(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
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
        _buildSegmentedToggle(),
      ],
    );
  }

  Widget _buildSegmentedToggle() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: DashboardTheme.background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildToggleOption(SalesYearFilter.all, 'All'),
          _buildToggleOption(SalesYearFilter.y2025, '2025'),
          _buildToggleOption(SalesYearFilter.y2026, '2026'),
        ],
      ),
    );
  }

  Widget _buildToggleOption(SalesYearFilter filter, String label) {
    final isSelected = _selectedYearFilter == filter;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedYearFilter = filter;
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

  Widget _buildSummaryAndLegendRow() {
    int total = 0;
    String caption = '';

    if (_selectedYearFilter == SalesYearFilter.all) {
      total = _products.fold(0, (sum, p) => sum + p.totalSold);
      caption = 'Total devices sold, 2025 and 2026';
    } else if (_selectedYearFilter == SalesYearFilter.y2025) {
      total = _products.fold(0, (sum, p) => sum + p.sold2025);
      caption = 'Devices sold in 2025';
    } else {
      total = _products.fold(0, (sum, p) => sum + p.sold2026);
      caption = 'Devices sold in 2026';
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
        if (_selectedYearFilter == SalesYearFilter.all) ...[
          const SizedBox(width: 8),
          _buildLegendItem(DashboardTheme.lightBlue, '2025'),
          const SizedBox(width: 10),
          _buildLegendItem(DashboardTheme.blue, '2026'),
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

  Widget _buildChartArea() {
    if (_isLoading) {
      return Container(
        height: 240,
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
        height: 200,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, style: DashboardTheme.bodyMuted),
            const SizedBox(height: 8),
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

    if (_products.isEmpty) {
      return Container(
        height: 180,
        alignment: Alignment.center,
        child: const Text('No products available.', style: DashboardTheme.bodyMuted),
      );
    }

    // Sort products highest -> lowest based on current year filter
    final sortedProducts = List<Product>.from(_products);
    sortedProducts.sort((a, b) {
      if (_selectedYearFilter == SalesYearFilter.all) {
        return b.totalSold.compareTo(a.totalSold);
      } else if (_selectedYearFilter == SalesYearFilter.y2025) {
        return b.sold2025.compareTo(a.sold2025);
      } else {
        return b.sold2026.compareTo(a.sold2026);
      }
    });

    // Determine max value for width scaling
    int maxVal = 1;
    for (final p in sortedProducts) {
      int val = 0;
      if (_selectedYearFilter == SalesYearFilter.all) {
        val = p.totalSold;
      } else if (_selectedYearFilter == SalesYearFilter.y2025) {
        val = p.sold2025;
      } else {
        val = p.sold2026;
      }
      if (val > maxVal) maxVal = val;
    }

    return Column(
      children: [
        for (final product in sortedProducts)
          _buildBarRow(product, maxVal),
      ],
    );
  }

  Widget _buildBarRow(Product product, int maxVal) {
    int val2025 = product.sold2025;
    int val2026 = product.sold2026;
    int totalVal = 0;

    if (_selectedYearFilter == SalesYearFilter.all) {
      totalVal = val2025 + val2026;
    } else if (_selectedYearFilter == SalesYearFilter.y2025) {
      totalVal = val2025;
    } else {
      totalVal = val2026;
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
                      child: _buildBarFill(val2025, val2026, totalVal),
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

  Widget _buildBarFill(int val2025, int val2026, int totalVal) {
    if (_selectedYearFilter == SalesYearFilter.all) {
      if (totalVal == 0) return const SizedBox();
      final flex2025 = val2025;
      final flex2026 = val2026;

      if (flex2025 == 0) {
        return Container(color: DashboardTheme.blue);
      }
      if (flex2026 == 0) {
        return Container(color: DashboardTheme.lightBlue);
      }

      return Row(
        children: [
          Expanded(
            flex: flex2025,
            child: Container(color: DashboardTheme.lightBlue),
          ),
          Expanded(
            flex: flex2026,
            child: Container(color: DashboardTheme.blue),
          ),
        ],
      );
    } else if (_selectedYearFilter == SalesYearFilter.y2025) {
      return Container(color: const Color(0xFF85B7EB));
    } else {
      return Container(color: DashboardTheme.blue);
    }
  }
}
