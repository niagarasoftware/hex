import 'dart:async';
import 'package:flutter/material.dart';
import '../data/dashboard_repository.dart';
import '../models/dealer.dart';
import '../theme/dashboard_theme.dart';

class DealerPanel extends StatefulWidget {
  final DashboardRepository repository;
  final ValueChanged<Dealer>? onDealerTap;
  final VoidCallback? onAddDealerTap;

  const DealerPanel({
    super.key,
    required this.repository,
    this.onDealerTap,
    this.onAddDealerTap,
  });

  @override
  State<DealerPanel> createState() => _DealerPanelState();
}

class _DealerPanelState extends State<DealerPanel> {
  bool _isLoading = true;
  String? _errorMessage;

  List<Dealer> _dealers = [];
  int _totalDealers = 0;
  Map<DealerStatus, int> _statusCounts = {
    DealerStatus.active: 0,
    DealerStatus.idle: 0,
    DealerStatus.newStatus: 0,
  };

  String _searchQuery = '';
  DealerStatus? _selectedStatusFilter;
  String _selectedSortBy = 'Most sales';
  int _visibleCount = 6;

  Timer? _debounceTimer;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final total = await widget.repository.fetchTotalDealersCount();
      final counts = await widget.repository.fetchDealerStatusCounts();
      final list = await widget.repository.fetchDealers(
        query: _searchQuery,
        filterStatus: _selectedStatusFilter,
        sortBy: _selectedSortBy,
        page: 1,
        pageSize: 150, // Fetch all matching dealers for responsive client slicing
      );

      if (!mounted) return;
      setState(() {
        _totalDealers = total;
        _statusCounts = counts;
        _dealers = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load dealers. Please try again.';
        _isLoading = false;
      });
    }
  }

  void _onSearchChanged(String query) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = query;
        _visibleCount = 6;
      });
      _loadData();
    });
  }

  void _setStatusFilter(DealerStatus? status) {
    setState(() {
      if (_selectedStatusFilter == status) {
        _selectedStatusFilter = null;
      } else {
        _selectedStatusFilter = status;
      }
      _visibleCount = 6;
    });
    _loadData();
  }

  void _setSortBy(String? sortBy) {
    if (sortBy == null) return;
    setState(() {
      _selectedSortBy = sortBy;
      _visibleCount = 6;
    });
    _loadData();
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
          _buildStatusSummaryBoxes(),
          const SizedBox(height: 10),
          _buildSearchAndSortRow(),
          const SizedBox(height: 10),
          _buildFilterChips(),
          const SizedBox(height: 10),
          _buildContentArea(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Text('Dealers', style: DashboardTheme.headerTitle),
            const SizedBox(width: 8),
            Text('$_totalDealers dealers', style: DashboardTheme.headerSubtitle),
          ],
        ),
        InkWell(
          onTap: widget.onAddDealerTap ?? () {},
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

  Widget _buildStatusSummaryBoxes() {
    final activeCount = _statusCounts[DealerStatus.active] ?? 0;
    final idleCount = _statusCounts[DealerStatus.idle] ?? 0;
    final newCount = _statusCounts[DealerStatus.newStatus] ?? 0;

    return Row(
      children: [
        Expanded(
          child: _buildStatusBox(
            title: 'Active',
            count: activeCount,
            status: DealerStatus.active,
            bgColor: DashboardTheme.activeBg,
            textColor: DashboardTheme.activeText,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildStatusBox(
            title: 'No sales 30d',
            count: idleCount,
            status: DealerStatus.idle,
            bgColor: DashboardTheme.idleBg,
            textColor: DashboardTheme.idleText,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildStatusBox(
            title: 'New this month',
            count: newCount,
            status: DealerStatus.newStatus,
            bgColor: DashboardTheme.newBg,
            textColor: DashboardTheme.newText,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBox({
    required String title,
    required int count,
    required DealerStatus status,
    required Color bgColor,
    required Color textColor,
  }) {
    final isSelected = _selectedStatusFilter == status;

    return InkWell(
      onTap: () => _setStatusFilter(status),
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? textColor : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w400,
                color: textColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndSortRow() {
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
                    onChanged: _onSearchChanged,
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
                      _onSearchChanged('');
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
              value: _selectedSortBy,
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
              onChanged: _setSortBy,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildChip(label: 'All', status: null),
          const SizedBox(width: 6),
          _buildChip(label: 'Active', status: DealerStatus.active),
          const SizedBox(width: 6),
          _buildChip(label: 'Idle', status: DealerStatus.idle),
          const SizedBox(width: 6),
          _buildChip(label: 'New', status: DealerStatus.newStatus),
        ],
      ),
    );
  }

  Widget _buildChip({required String label, required DealerStatus? status}) {
    final isSelected = _selectedStatusFilter == status;

    return InkWell(
      onTap: () => _setStatusFilter(status),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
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

  Widget _buildContentArea() {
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

    if (_dealers.isEmpty) {
      return Container(
        height: 180,
        alignment: Alignment.center,
        child: const Text(
          'No dealers match. Try another name, mobile or city.',
          style: DashboardTheme.bodyMuted,
          textAlign: TextAlign.center,
        ),
      );
    }

    final visibleDealers = _dealers.take(_visibleCount).toList();
    final hasMore = _dealers.length > _visibleCount;

    return Column(
      children: [
        for (final dealer in visibleDealers) _buildDealerRow(dealer),
        if (hasMore) ...[
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () {
                setState(() {
                  _visibleCount += 6;
                });
              },
              child: Text(
                'Load more (${_dealers.length - _visibleCount} remaining)',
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

  Widget _buildDealerRow(Dealer dealer) {
    final avatarColor = DashboardTheme.getAvatarColor(dealer.id);
    final statusBg = DashboardTheme.getStatusBg(dealer.status);
    final statusText = DashboardTheme.getStatusText(dealer.status);
    final statusLabel = DashboardTheme.getStatusLabel(dealer.status);

    return InkWell(
      onTap: () {
        if (widget.onDealerTap != null) {
          widget.onDealerTap!(dealer);
        }
      },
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

            // Name & Subtitle (City · Mobile)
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
                    '${dealer.city} · +91 ${dealer.mobile}',
                    style: DashboardTheme.bodyMuted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Devices sold
            Text(
              '${dealer.devicesSold} sold',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: DashboardTheme.textDark,
              ),
            ),
            const SizedBox(width: 8),

            // Status badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: statusText,
                ),
              ),
            ),
            const SizedBox(width: 4),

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
