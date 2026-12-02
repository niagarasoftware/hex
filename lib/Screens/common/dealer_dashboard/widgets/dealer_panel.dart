import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../layouts/user_layout.dart';
import '../../../../models/user_model.dart';
import '../../../../providers/user_provider.dart';
import '../../../../utils/enums.dart';
import '../dealer_dashboard_page.dart';
import '../dealer_dashboard_view_model.dart';
import '../models/dashboard_dealer.dart';
import '../theme/dashboard_theme.dart';

class DealerPanel extends StatefulWidget {
  final bool isNarrow;

  const DealerPanel({
    super.key,
    required this.isNarrow,
  });

  @override
  State<DealerPanel> createState() => _DealerPanelState();
}

class _DealerPanelState extends State<DealerPanel> {
  Timer? _debounceTimer;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query, DealerDashboardViewModel vm) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      vm.setSearchQuery(query);
    });
  }

  void _handleRowTap(BuildContext context, DashboardDealer dealer, DealerDashboardViewModel vm) {
    final userProvider = context.read<UserProvider>();

    if (dealer.isSubdealer || vm.userRole == UserRole.admin) {
      final user = UserModel(
        token: userProvider.loggedInUser.token,
        id: dealer.userId,
        name: dealer.name,
        role: UserRole.dealer,
        countryCode: dealer.countryCode,
        mobileNo: dealer.mobile,
        email: dealer.email,
        configPermission: false,
        password: userProvider.loggedInUser.password,
      );

      userProvider.pushViewedCustomer(user);

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PopScope(
            canPop: true,
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) {
                userProvider.popViewedCustomer();
              }
            },
            child: Scaffold(
              body: DealerDashboardPage(
                userRole: UserRole.dealer,
                overrideUserId: dealer.userId,
                overrideCustomerName: dealer.name,
              ),
            ),
          ),
        ),
      );
    } else {
      final user = UserModel(
        token: userProvider.loggedInUser.token,
        id: dealer.userId,
        name: dealer.name,
        role: UserRole.customer,
        countryCode: dealer.countryCode,
        mobileNo: dealer.mobile,
        email: dealer.email,
        configPermission: false,
        password: userProvider.loggedInUser.password,
      );

      userProvider.pushViewedCustomer(user);

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PopScope(
            canPop: true,
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) {
                userProvider.popViewedCustomer();
              }
            },
            child: const CustomerScreenLayout(),
          ),
        ),
      );
    }
  }

  void _handleAddTap(BuildContext context, DealerDashboardViewModel vm) {
    final nameController = TextEditingController();
    final mobileController = TextEditingController();
    final cityController = TextEditingController();

    final targetRoleName = vm.userRole == UserRole.admin ? 'Dealer' : 'Customer';

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: Text(
            'Add New $targetRoleName',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: DashboardTheme.textDark),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: '$targetRoleName Name',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: mobileController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cityController,
                decoration: const InputDecoration(
                  labelText: 'City',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$targetRoleName "${nameController.text}" added.')),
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
          _buildHeader(context, vm),
          const SizedBox(height: 10),
          _buildSearchAndSortRow(vm),
          const SizedBox(height: 10),
          if (widget.isNarrow)
            _buildContentArea(context, vm)
          else
            Expanded(
              child: _buildContentArea(context, vm),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, DealerDashboardViewModel vm) {
    final userProvider = context.watch<UserProvider>();
    final bool showBackButton = userProvider.viewedCustomer != null;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            if (showBackButton) ...[
              Container(
                width: 32,
                height: 32,
                margin: const EdgeInsets.only(right: 8),
                decoration: const BoxDecoration(
                  color: DashboardTheme.primaryNavy,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: 'Back to previous dashboard',
                  onPressed: () {
                    if (userProvider.viewedCustomer != null) {
                      userProvider.popViewedCustomer();
                    }
                    Navigator.maybePop(context);
                  },
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
            Text(vm.listTitle, style: DashboardTheme.headerTitle),
            const SizedBox(width: 8),
            Text(
              '${vm.totalDealersCount} ${vm.listTitle.toLowerCase()}',
              style: DashboardTheme.headerSubtitle,
            ),
          ],
        ),
        InkWell(
          onTap: () => _handleAddTap(context, vm),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: DashboardTheme.primaryNavy,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 14, color: Colors.white),
                SizedBox(width: 4),
                Text(
                  'Add',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchAndSortRow(DealerDashboardViewModel vm) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 36,
            decoration: BoxDecoration(
              color: DashboardTheme.background,
              borderRadius: BorderRadius.circular(10),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                const Icon(Icons.search, size: 16, color: DashboardTheme.muted),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (q) => _onSearchChanged(q, vm),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: DashboardTheme.textDark,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Search name, mobile or city',
                      hintStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                        color: DashboardTheme.muted,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (_searchController.text.isNotEmpty)
                  GestureDetector(
                    onTap: () {
                      _searchController.clear();
                      vm.setSearchQuery('');
                    },
                    child: const Icon(Icons.close, size: 14, color: DashboardTheme.muted),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: DashboardTheme.background,
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: vm.selectedSortBy,
              icon: const Icon(Icons.arrow_drop_down, size: 18, color: DashboardTheme.muted),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: DashboardTheme.textDark,
              ),
              items: const [
                DropdownMenuItem(value: 'Most sales', child: Text('Most sales')),
                DropdownMenuItem(value: 'A–Z', child: Text('A–Z')),
                DropdownMenuItem(value: 'Recent', child: Text('Recent')),
              ],
              onChanged: (val) {
                if (val != null) vm.setSortBy(val);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContentArea(BuildContext context, DealerDashboardViewModel vm) {
    if (vm.isDealersLoading) {
      return Container(
        height: 220,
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

    if (vm.dealersError != null) {
      return Container(
        height: 180,
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(vm.dealersError!, style: DashboardTheme.bodyMuted),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => vm.loadDealers(),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    }

    final subdealers = vm.subDealerList;
    final customers = vm.customerList;

    if (subdealers.isEmpty && customers.isEmpty) {
      return Container(
        height: 180,
        alignment: Alignment.center,
        child: Text(
          'No ${vm.listTitle.toLowerCase()} match. Try another name, mobile or city.',
          style: DashboardTheme.bodyMuted,
          textAlign: TextAlign.center,
        ),
      );
    }

    if (subdealers.isNotEmpty && customers.isNotEmpty) {
      final content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Dealers', subdealers.length),
          for (final dealer in subdealers) _buildDealerRow(context, dealer, vm),
          const SizedBox(height: 12),
          _buildSectionHeader('Customers', customers.length),
          for (final dealer in customers) _buildDealerRow(context, dealer, vm),
        ],
      );

      if (widget.isNarrow) return content;
      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: content,
      );
    }

    final dealers = vm.filteredDealers;

    if (widget.isNarrow) {
      return ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: dealers.length,
        itemBuilder: (context, index) {
          return _buildDealerRow(context, dealers[index], vm);
        },
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      itemCount: dealers.length,
      itemBuilder: (context, index) {
        return _buildDealerRow(context, dealers[index], vm);
      },
    );
  }

  Widget _buildSectionHeader(String title, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Text(
        '$title ($count)',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: DashboardTheme.blue,
        ),
      ),
    );
  }

  Widget _buildDealerRow(
    BuildContext context,
    DashboardDealer dealer,
    DealerDashboardViewModel vm,
  ) {
    final avatarColor = DashboardTheme.getAvatarColor(dealer.id);

    return InkWell(
      onTap: () => _handleRowTap(context, dealer, vm),
      hoverColor: DashboardTheme.background,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: DashboardTheme.background, width: 1),
          ),
        ),
        child: Row(
          children: [
            // 28px initials avatar
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: avatarColor.bg,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                dealer.initials,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: avatarColor.text,
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Name & Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dealer.name,
                    style: DashboardTheme.bodyDark,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    dealer.city.trim().isNotEmpty
                        ? '${dealer.city} · +${dealer.countryCode} ${dealer.mobile}'
                        : '+${dealer.countryCode} ${dealer.mobile}',
                    style: DashboardTheme.bodyMuted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Devices sold (hidden if 0)
            if (dealer.devicesSold > 0) ...[
              Text(
                '${dealer.devicesSold} sold',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: DashboardTheme.textDark,
                ),
              ),
              const SizedBox(width: 8),
            ],

            // Chevron
            const Icon(
              Icons.chevron_right,
              size: 16,
              color: DashboardTheme.muted,
            ),
          ],
        ),
      ),
    );
  }
}
