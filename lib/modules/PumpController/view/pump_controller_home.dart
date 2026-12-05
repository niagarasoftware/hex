import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hex/modules/PumpController/view/pump_dashboard_screen.dart';
import 'package:hex/utils/constants.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../StateManagement/mqtt_payload_provider.dart';
import '../../../models/customer/site_model.dart';
import '../../../providers/user_provider.dart';
import '../../../services/mqtt_service.dart';
import '../../../utils/formatters.dart';
import '../../../view_models/customer/customer_screen_controller_view_model.dart';
import '../../../views/common/user_dashboard/widgets/valve_status_legend.dart';
import '../../../views/customer/controller_settings/settings_menu_narrow.dart';
import '../../Logs/view/pump_logs_home.dart';
import '../../Preferences/view/standalone_settings.dart';
import '../model/pump_controller_data_model.dart';

class PumpControllerHome extends StatefulWidget {
  final int userId;
  final int customerId;
  final MasterControllerModel masterData;

  const PumpControllerHome({
    super.key,
    required this.userId,
    required this.customerId,
    required this.masterData,
  });

  @override
  State<PumpControllerHome> createState() => _PumpControllerHomeState();
}

class _PumpControllerHomeState extends State<PumpControllerHome> {
  int _selectedIndex = 0;
  int _refreshCounter = 0;
  late String _currentTime;
  late PageController _pageController;
  late bool isPumpWithValveModel;

  @override
  void initState() {
    super.initState();
    _currentTime = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    _pageController = PageController(initialPage: _selectedIndex);
    isPumpWithValveModel = AppConstants.pumpWithValveModelList.contains(widget.masterData.modelId);
  }

  @override
  void didUpdateWidget(covariant PumpControllerHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.masterData.modelId != widget.masterData.modelId) {
      isPumpWithValveModel =
          AppConstants.pumpWithValveModelList.contains(widget.masterData.modelId);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
      _pageController.jumpToPage(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSmallScreen = MediaQuery.of(context).size.width <= 600;

    return WillPopScope(
      onWillPop: () async {
        if (_selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
          _pageController.jumpToPage(0);
          return false;
        }
        return true;
      },
      child: Scaffold(
        body: Column(
          children: [
            if (AppConstants.pumpWithValveModelList
                .contains(widget.masterData.modelId))
              buildValveStatusLegend(false),

            Expanded(
              child: isSmallScreen
                  ? _buildSmallScreen()
                  : _buildLargeScreen(),
            ),
          ],
        ),

        bottomNavigationBar: !kIsWeb ? BottomNavigationBar(
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),

            if (isPumpWithValveModel) ...[
              const BottomNavigationBarItem(
                icon: Icon(Icons.touch_app_outlined),
                activeIcon: Icon(Icons.touch_app_rounded),
                label: 'Standalone',
              ),

              if (!AppConstants.pumpWithLightModelList
                  .contains(widget.masterData.modelId))
                const BottomNavigationBarItem(
                  icon: Icon(Icons.schedule_outlined),
                  activeIcon: Icon(Icons.schedule_rounded),
                  label: 'Program',
                ),
            ],

            const BottomNavigationBarItem(
              icon: Icon(Icons.assessment_outlined),
              activeIcon: Icon(Icons.assessment),
              label: 'Logs',
            ),

            const BottomNavigationBarItem(
              icon: Icon(Icons.settings_outlined),
              activeIcon: Icon(Icons.settings),
              label: 'Settings',
            ),
          ],
          currentIndex: _selectedIndex,
          backgroundColor: Theme.of(context).primaryColorDark,
          unselectedItemColor: Colors.white54,
          selectedItemColor: Colors.white,
          type: BottomNavigationBarType.fixed,
          elevation: 8.0,
          onTap: _onItemTapped,
        )
            : null,
      ),
    );
  }

  Widget _buildLargeScreen() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isMiddle = constraints.maxWidth < 900;
        return Container(
          color: const Color(0xFFF4F7F6),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 12),
              _buildTopBar(isMiddle),
              const SizedBox(height: 12),
              Expanded(
                child: PumpDashboardScreen(
                  userId: widget.userId,
                  customerId: widget.customerId,
                  masterData: widget.masterData,
                  refreshTrigger: _refreshCounter,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTopBar(bool isMiddle) {
    final vm = context.watch<CustomerScreenControllerViewModel>();
    final mqttProvider = context.watch<MqttPayloadProvider>();
    final userProvider = context.watch<UserProvider>();

    final bool showBackButton = userProvider.viewedCustomer != null;
    final siteList = vm.mySiteList.data;
    final int safeSiteIdx =
        siteList.isNotEmpty ? vm.sIndex.clamp(0, siteList.length - 1) : 0;
    final String currentSite = vm.myCurrentSite.isNotEmpty
        ? vm.myCurrentSite
        : (siteList.isNotEmpty ? siteList[safeSiteIdx].groupName : 'Site');

    final List<MasterControllerModel> masterList = siteList.isNotEmpty
        ? siteList[safeSiteIdx].master
        : <MasterControllerModel>[widget.masterData];
    final int safeMasterIdx =
        masterList.isNotEmpty ? vm.mIndex.clamp(0, masterList.length - 1) : 0;
    final MasterControllerModel currentMaster = masterList.isNotEmpty
        ? masterList[safeMasterIdx]
        : widget.masterData;

    final bool matchingMqttDevice = mqttProvider.liveDateAndTime.isNotEmpty &&
        (mqttProvider.activeDeviceId.isEmpty ||
            mqttProvider.activeDeviceId == currentMaster.deviceId);
    final bool hasLiveMessageTime = currentMaster.live != null &&
        currentMaster.live!.cD.isNotEmpty &&
        currentMaster.live!.cT.isNotEmpty;

    final String rawSyncTime = matchingMqttDevice
        ? mqttProvider.liveDateAndTime
        : (hasLiveMessageTime
            ? '${currentMaster.live!.cD} ${currentMaster.live!.cT}'
            : '');
    final String formattedSyncTime = rawSyncTime.isNotEmpty
        ? 'Last sync - ${Formatters.formatDateTime(rawSyncTime)}'
        : 'Last sync - $_currentTime';

    final backButtonWidget =
        showBackButton ? _buildBackButton(context, userProvider) : null;
    final siteWidget =
        _buildSiteDropdownPill(siteList, safeSiteIdx, currentSite, vm);
    final masterWidget = _buildMasterDropdownPill(
        masterList, safeMasterIdx, currentMaster, vm);

    return StreamBuilder<PumpControllerData?>(
      initialData: MqttService().pumpDashboardPayload,
      stream: MqttService().pumpDashboardPayloadStream,
      builder: (context, snapshot) {
        final pumpData = snapshot.data;
        final refreshWidget = _buildRefreshButton(vm, pumpData);
        final timeWidget = _buildDateTimePill(formattedSyncTime);
        final statusWidget = _buildSystemStatusPill(vm, pumpData);

        if (isMiddle) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    if (backButtonWidget != null) ...[
                      backButtonWidget,
                      const SizedBox(width: 10),
                    ],
                    siteWidget,
                    const SizedBox(width: 10),
                    masterWidget,
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    refreshWidget,
                    const SizedBox(width: 10),
                    timeWidget,
                    const SizedBox(width: 10),
                    statusWidget,
                  ],
                ),
              ),
            ],
          );
        }

        return Row(
          children: [
            if (backButtonWidget != null) ...[
              backButtonWidget,
              const SizedBox(width: 10),
            ],
            siteWidget,
            const SizedBox(width: 10),
            masterWidget,
            const Spacer(),
            refreshWidget,
            const SizedBox(width: 10),
            timeWidget,
            const SizedBox(width: 10),
            statusWidget,
          ],
        );
      },
    );
  }

  Widget _buildBackButton(BuildContext context, UserProvider userProvider) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: colorScheme.primary,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: 'Back to customer list',
        onPressed: () {
          if (userProvider.viewedCustomer != null) {
            userProvider.popViewedCustomer();
          }
          Navigator.maybePop(context);
        },
        icon: Icon(
          Icons.arrow_back_rounded,
          size: 20,
          color: colorScheme.onPrimary,
        ),
      ),
    );
  }

  Widget _buildSiteDropdownPill(
    List<Group> siteList,
    int safeSiteIdx,
    String currentSite,
    CustomerScreenControllerViewModel vm,
  ) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x05000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.location_on_outlined,
              size: 15, color: Color(0xFF64748B)),
          const SizedBox(width: 6),
          if (siteList.length > 1)
            DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: safeSiteIdx,
                isDense: true,
                icon: const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(Icons.arrow_drop_down,
                      size: 18, color: Color(0xFF64748B)),
                ),
                items: List.generate(siteList.length, (index) {
                  return DropdownMenuItem<int>(
                    value: index,
                    child: Text(
                      siteList[index].groupName,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  );
                }),
                onChanged: (selectedIndex) {
                  if (selectedIndex != null && selectedIndex != safeSiteIdx) {
                    vm.siteOnChanged(siteList[selectedIndex].groupName);
                  }
                },
                dropdownColor: Colors.white,
                focusColor: Colors.transparent,
              ),
            )
          else ...[
            Text(
              currentSite,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down,
                size: 18, color: Color(0xFF64748B)),
          ],
        ],
      ),
    );
  }

  String _masterLabel(MasterControllerModel master) {
    final String primary = master.categoryName.isNotEmpty
        ? master.categoryName
        : master.deviceName;
    final String secondary = master.deviceName.isNotEmpty &&
            master.deviceName != primary
        ? master.deviceName
        : (master.modelName.isNotEmpty && master.modelName != primary
            ? master.modelName
            : '');
    return secondary.isNotEmpty ? '$primary · $secondary' : primary;
  }

  Widget _buildMasterDropdownPill(
    List<MasterControllerModel> masterList,
    int safeMasterIdx,
    MasterControllerModel currentMaster,
    CustomerScreenControllerViewModel vm,
  ) {
    final String currentLabel = _masterLabel(currentMaster);
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x05000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.memory_rounded, size: 15, color: Color(0xFF64748B)),
          const SizedBox(width: 6),
          if (masterList.length > 1)
            DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: safeMasterIdx,
                isDense: true,
                icon: const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(Icons.arrow_drop_down,
                      size: 18, color: Color(0xFF64748B)),
                ),
                selectedItemBuilder: (context) {
                  return List.generate(masterList.length, (index) {
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _masterLabel(masterList[index]),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    );
                  });
                },
                items: List.generate(masterList.length, (index) {
                  final master = masterList[index];
                  return DropdownMenuItem<int>(
                    value: index,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _masterLabel(master),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        if (master.modelName.isNotEmpty)
                          Text(
                            master.modelName,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
                onChanged: (selectedIndex) {
                  if (selectedIndex != null && selectedIndex != safeMasterIdx) {
                    vm.masterOnChanged(selectedIndex);
                  }
                },
                dropdownColor: Colors.white,
                focusColor: Colors.transparent,
              ),
            )
          else ...[
            Text(
              currentLabel,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down,
                size: 18, color: Color(0xFF64748B)),
          ],
        ],
      ),
    );
  }

  Widget _buildRefreshButton(
    CustomerScreenControllerViewModel vm,
    PumpControllerData? pumpData,
  ) {
    final bool isRefreshing =
        vm.onRefresh || (pumpData != null && pumpData.dataFetchingStatus == 2);
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x05000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: 'Refresh',
        onPressed: () {
          setState(() {
            _refreshCounter++;
          });
          vm.onRefreshClicked();
        },
        icon: isRefreshing
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF10B981),
                ),
              )
            : const Icon(Icons.refresh, size: 20, color: Color(0xFF475569)),
      ),
    );
  }

  Widget _buildDateTimePill(String formattedSyncTime) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x05000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Text(
        formattedSyncTime,
        style: const TextStyle(
          fontSize: 12.5,
          color: Color(0xFF475569),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildSystemStatusPill(
    CustomerScreenControllerViewModel vm,
    PumpControllerData? pumpData,
  ) {
    final int? status = pumpData?.dataFetchingStatus;
    final bool isOnline = status == 1 || (status == null && !vm.isNotCommunicate);
    final bool isSyncing = status == 2;
    final Color dotColor = isOnline
        ? const Color(0xFF10B981)
        : (isSyncing ? const Color(0xFFD97706) : const Color(0xFFDC2626));
    final Color textColor = isOnline
        ? const Color(0xFF047857)
        : (isSyncing ? const Color(0xFFB45309) : const Color(0xFFDC2626));
    final Color borderColor = (!isOnline && !isSyncing)
        ? const Color(0xFFFECACA)
        : (isSyncing ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0));
    final String label = isOnline
        ? 'System Online'
        : (isSyncing ? 'Syncing...' : 'Controller Offline');

    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
        boxShadow: const [
          BoxShadow(
              color: Color(0x05000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallScreen() {

    return PageView(
      physics: const NeverScrollableScrollPhysics(),
      controller: _pageController,
      children: [
        PumpDashboardScreen(
          userId: widget.userId,
          customerId: widget.customerId,
          masterData: widget.masterData,
        ),
        if (isPumpWithValveModel) ...[
          StandAloneSettings(
            userId: widget.userId,
            customerId: widget.customerId,
            masterData: widget.masterData,
            selectedIndex: _selectedIndex,
          ),
          if(!AppConstants.pumpWithLightModelList.contains(widget.masterData.modelId))
            StandAloneSettings(
              userId: widget.userId,
              customerId: widget.customerId,
              masterData: widget.masterData,
              selectedIndex: _selectedIndex,
            ),
        ],
        PumpLogsHome(
          userId: widget.customerId,
          controllerId: widget.masterData.controllerId,
          masterData: widget.masterData,
        ),
        const SettingsMenuNarrow()
      ],
      onPageChanged: (index) {
        setState(() {
          _selectedIndex = index;
        });
      },
    );
  }
}
