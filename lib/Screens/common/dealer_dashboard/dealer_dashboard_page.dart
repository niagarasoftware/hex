import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/user_provider.dart';
import '../../../repository/repository.dart';
import '../../../services/http_service.dart';
import '../../../utils/enums.dart';
import 'dealer_dashboard_view_model.dart';
import 'models/dashboard_product.dart';
import 'theme/dashboard_theme.dart';
import 'widgets/dealer_panel.dart';
import 'widgets/product_row_panel.dart';
import 'widgets/sales_graph_panel.dart';

class DealerDashboardPage extends StatefulWidget {
  final UserRole userRole;
  final int? overrideUserId;
  final String? overrideCustomerName;

  const DealerDashboardPage({
    super.key,
    required this.userRole,
    this.overrideUserId,
    this.overrideCustomerName,
  });

  @override
  State<DealerDashboardPage> createState() => _DealerDashboardPageState();
}

class _DealerDashboardPageState extends State<DealerDashboardPage> {
  DashboardProduct? _selectedProduct;

  @override
  Widget build(BuildContext context) {
    final loggedInUser = context.read<UserProvider>().loggedInUser;
    final targetUserId = widget.overrideUserId ?? loggedInUser.id;

    return ChangeNotifierProvider(
      create: (_) => DealerDashboardViewModel(
        repository: Repository(HttpService()),
        userId: targetUserId,
        userRole: widget.userRole,
      ),
      child: Container(
        color: DashboardTheme.background,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;

            if (isWide) {
              // Wide Layout: Single screen viewport without page scroll
              return Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Expanded(
                            flex: 115,
                            child: DealerPanel(isNarrow: false),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 100,
                            child: SalesGraphPanel(
                              isNarrow: false,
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
                      isNarrow: false,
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
            }

            // Narrow / Mobile Layout (< 900px): One scrolling column -> Dealers -> Sales -> Products
            return SingleChildScrollView(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                children: [
                  const DealerPanel(isNarrow: true),
                  const SizedBox(height: 12),
                  SalesGraphPanel(
                    isNarrow: true,
                    onProductTap: (product) {
                      setState(() {
                        _selectedProduct = product;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  ProductRowPanel(
                    isNarrow: true,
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
    );
  }
}
