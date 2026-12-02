import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:hex/Constants/constants.dart';
import 'package:hex/Constants/properties.dart';
import 'package:hex/modules/PumpController/view/pump_with_valves.dart';
import 'package:hex/repository/repository.dart';
import 'package:hex/services/mqtt_service.dart';
import 'package:hex/utils/constants.dart';
import 'package:hex/utils/environment.dart';
import 'package:hex/utils/snack_bar.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

import '../../../models/customer/site_model.dart';
import '../../../Screens/dashboard/wave_view.dart';
import '../../../Widgets/sized_image.dart';
import '../../../flavors.dart';
import '../../../services/communication_service.dart';
import '../../../services/http_service.dart';
import '../model/pump_controller_data_model.dart';
import '../widget/custom_bouncing_button.dart';
import '../widget/custom_countdown_timer.dart';
import '../widget/custom_gauge.dart';
import '../widget/mode_card.dart';

class PumpDashboardScreen extends StatefulWidget {
  final int userId, customerId;
  final MasterControllerModel masterData;
  final int refreshTrigger;
  const PumpDashboardScreen({
    super.key,
    required this.userId,
    required this.customerId,
    required this.masterData,
    this.refreshTrigger = 0,
  });

  @override
  State<PumpDashboardScreen> createState() => _PumpDashboardScreenState();
}

class _PumpDashboardScreenState extends State<PumpDashboardScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _controller2;
  String _formattedTime = "00:00:00";
  int requestedLive = 0;
  bool hasRequestedLive = false;
  final MqttService mqttService = MqttService();
  final Repository repository = Repository(HttpService());
  late Animation<double> _animation2;

  String _lastDebugSignature = '';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(seconds: 1),
      vsync: this,
    );
    _controller2 = AnimationController(
      duration: const Duration(milliseconds: 400),
      reverseDuration: const Duration(milliseconds: 500),
      vsync: this,
    )..repeat(reverse: true);
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
    _controller.repeat();
    final cm = widget.masterData.live?.cM;
    mqttService.pumpDashboardPayload = cm is PumpControllerData ? cm : null;
    _animation2 = Tween<double>(begin: 1.0, end: 0.0).animate(_controller2);
    if (mounted) {
      getLive();
    }
  }

  @override
  void didUpdateWidget(covariant PumpDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.masterData.controllerId != widget.masterData.controllerId ||
        oldWidget.masterData.deviceId != widget.masterData.deviceId) {
      requestedLive = 0;
      final cm = widget.masterData.live?.cM;
      mqttService.pumpDashboardPayload = cm is PumpControllerData ? cm : null;
      getLive();
    } else if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      getLive();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _controller2.dispose();
    super.dispose();
  }

  Future<void> liveRequest() async {
    await context.read<CommunicationService>().sendCommand(
          payload: AppConstants.wlcModelList.contains(widget.masterData.modelId)
              ? '*${jsonEncode({"sentSms": "#live"})}#'
              : jsonEncode({"sentSms": "#live"}),
          serverMsg: '',
        );
  }

  Future<void> getLive() async {
    liveRequest();
    final payload = mqttService.pumpDashboardPayload;
    if (mounted && payload != null) {
      setState(() {
        payload.dataFetchingStatus = 2;
      });
      Future.delayed(const Duration(seconds: 10), () {
        if (mounted &&
            mqttService.pumpDashboardPayload != null &&
            mqttService.pumpDashboardPayload!.dataFetchingStatus != 1) {
          setState(() {
            mqttService.pumpDashboardPayload!.dataFetchingStatus = 3;
          });
        }
      });
    }
  }

  void handleLiveRequest() async {
    final payload = mqttService.pumpDashboardPayload;
    if (payload != null && payload.dataFetchingStatus == 1) {
      if (requestedLive != 1 && payload.pumps.any((e) => e.status == 1)) {
        await Future.delayed(const Duration(seconds: 1));
        liveRequest();
        if (mounted) {
          setState(() {
            requestedLive = 1;
          });
        }
      } else if (requestedLive != 2 &&
          payload.pumps.every((e) => e.status == 0)) {
        await Future.delayed(const Duration(seconds: 1));
        liveRequest();
        if (mounted) {
          setState(() {
            requestedLive = 2;
          });
        }
      }
    }
  }

  String getCommunicationType(String version) {
    return version.startsWith('1')
        ? version.replaceFirst('1', 'L')
        : version.startsWith('2')
            ? version.replaceFirst('2', 'G')
            : version.startsWith('3')
                ? version.replaceFirst('3', 'W')
                : version;
  }

  double _toD(dynamic value) => double.tryParse(value.toString().trim()) ?? 0;

  String _fmt(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);

  double _at(List<String> list, int i) => i < list.length ? _toD(list[i]) : 0;

  String _currentAt(PumpControllerData data, int i) {
    final parts = data.current.toString().split(',');
    if (parts.isEmpty) return '- A';
    final idx = i < 0 ? parts.length - 1 : i;
    if (idx < 0 || idx >= parts.length) return '- A';
    final raw = parts[idx].trim();
    if (raw.isEmpty || raw == '-') return '- A';
    return '${raw.length > 2 ? raw.substring(2) : raw} A';
  }

  bool _reasonIsOn(dynamic pumpItem) {
    if (pumpItem.reasonCode == 0) return pumpItem.status == 1;
    final reason = pumpItem.reason.toString();
    final hasOn = RegExp(r'\bon\b', caseSensitive: false).hasMatch(reason);
    final hasOff = RegExp(r'\boff\b', caseSensitive: false).hasMatch(reason);
    return hasOn && !hasOff;
  }

  void _debugPhaseData(PumpControllerData data) {
    if (!kDebugMode) return;

    final signature = [
      data.voltage,
      data.current,
      data.power,
      data.powerFactor,
      data.dataFetchingStatus,
      data.pumps.map((p) => '${p.reasonCode}:${p.status}:${p.reason}').join(';'),
    ].join('|');
    if (signature == _lastDebugSignature) return;
    _lastDebugSignature = signature;

    final voltage = data.voltage.toString().split(',');
    final current = data.current.toString().split(',');
    const labels = ['R', 'Y', 'B'];
    final lineToLine =
        _at(voltage, 0) > 300 && _at(voltage, 1) > 300 && _at(voltage, 2) > 300;

    final b = StringBuffer();
    b.writeln('══════════ PUMP DASHBOARD PHASE DEBUG ══════════');
    b.writeln(
        'model=${widget.masterData.modelId} | flavor=${F.name} | numberOfPumps=${data.numberOfPumps} | dataFetchingStatus=${data.dataFetchingStatus}');
    b.writeln('RAW voltage="${data.voltage}"');
    b.writeln('RAW current="${data.current}"');
    b.writeln('RAW power="${data.power}"');
    b.writeln('RAW powerFactor="${data.powerFactor}"');
    b.writeln('RAW energyParameters="${data.energyParameters}"');
    b.writeln(
        'voltage mode => ${lineToLine ? "LINE-TO-LINE (all > 300)" : "PHASE-TO-NEUTRAL"}');
    for (var i = 0; i < 3; i++) {
      final vRaw = i < voltage.length ? voltage[i] : '<missing>';
      final cRaw = i < current.length ? current[i] : '<missing>';
      b.writeln(
          '${labels[i]} | voltage raw="$vRaw" parsed=${_at(voltage, i)} | current raw="$cRaw" shown="${_currentAt(data, i)}"');
    }
    for (var i = 0; i < data.pumps.length; i++) {
      final p = data.pumps[i];
      b.writeln(
          'PUMP[$i] status=${p.status} reasonCode=${p.reasonCode} reason="${p.reason}"');
    }
    b.writeln('════════════════════════════════════════════════');
    debugPrint(b.toString());
  }

  @override
  Widget build(BuildContext context) {
    if (!hasRequestedLive) {
      hasRequestedLive = true;
      Future.microtask(() => handleLiveRequest());
    }

    return Container(
      color: const Color(0xFFF4F7F6),
      child: StreamBuilder<PumpControllerData?>(
        initialData: mqttService.pumpDashboardPayload,
        stream: mqttService.pumpDashboardPayloadStream,
        builder: (BuildContext context,
            AsyncSnapshot<PumpControllerData?> snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              (!snapshot.hasData || snapshot.data == null)) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data == null) {
            return const Center(
              child: Text(
                'Data not available',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 14),
              ),
            );
          }
          final data = snapshot.data!;
          _debugPhaseData(data);

          final int pumpCount =
              min(int.tryParse(data.numberOfPumps) ?? 0, data.pumps.length);

          return LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 780;

              return RefreshIndicator(
                onRefresh: getLive,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 24),
                  children: [
                      // 1. STATUS / CONNECTION BANNER
                      _buildStatusBanner(data),
                      const SizedBox(height: 14),

                      // 2. TOP ROW: DEVICE INFO CARD + POWER SUPPLY CARD
                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 4,
                              child: _buildDeviceInfoCard(data),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 8,
                              child: _buildPowerSupplyCard(data, isWide: true),
                            ),
                          ],
                        )
                      else ...[
                        _buildDeviceInfoCard(data),
                        const SizedBox(height: 14),
                        _buildPowerSupplyCard(data, isWide: false),
                      ],
                      const SizedBox(height: 14),

                      // 3. PUMPS GRID (2 per row on wide, 1 per row on narrow)
                      if (isWide) ...[
                        for (int i = 0; i < pumpCount; i += 2) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: buildNewPumpDetails(
                                    index: i, pumpData: data),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: (i + 1 < pumpCount)
                                    ? buildNewPumpDetails(
                                        index: i + 1, pumpData: data)
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],
                      ] else ...[
                        for (int i = 0; i < pumpCount; i++) ...[
                          buildNewPumpDetails(index: i, pumpData: data),
                          const SizedBox(height: 14),
                        ],
                      ],

                      // 4. LIGHT CONTROL CARD
                      if (widget.masterData.configObjects
                              .any((e) => e.objectId == 19) &&
                          !AppConstants.pumpWithLightModelList
                              .contains(widget.masterData.modelId) &&
                          data.pumps.any((p) => p is PumpValveModel)) ...[
                        _buildLight(
                          data.pumps.firstWhere((pump) => pump is PumpValveModel)
                              as PumpValveModel,
                          data,
                        ),
                        const SizedBox(height: 14),
                      ],

                      // 5. PUMP WITH VALVES MODULE
                      if (AppConstants.pumpWithValveModelList
                              .contains(widget.masterData.modelId) &&
                          data.pumps.any((p) => p is PumpValveModel))
                        PumpWithValves(
                          valveData: data.pumps
                                  .firstWhere((pump) => pump is PumpValveModel)
                              as PumpValveModel,
                          dataFetchingStatus: data.dataFetchingStatus,
                          userId: widget.userId,
                          customerId: widget.customerId,
                          masterData: widget.masterData,
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      );
  }

  // ---------------------------------------------------------------------------
  // 1. OFFLINE / POWER STATUS BANNER
  // ---------------------------------------------------------------------------
  Widget _buildStatusBanner(PumpControllerData data) {
    final bool hasPowerBanner = data.pumps.isNotEmpty &&
        [30, 31].contains(data.pumps[0].reasonCode) &&
        data.dataFetchingStatus == 1;

    if (hasPowerBanner) {
      final bool isPowerOff = data.pumps[0].reasonCode == 30;
      return FadeTransition(
        opacity: isPowerOff ? _animation2 : const AlwaysStoppedAnimation(1.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color:
                isPowerOff ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isPowerOff
                  ? const Color(0xFFFECACA)
                  : const Color(0xFFA7F3D0),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.electric_bolt_rounded,
                size: 20,
                color: isPowerOff
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF16A34A),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isPowerOff ? 'Power off detected' : 'Power on restored',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: isPowerOff
                        ? const Color(0xFFB91C1C)
                        : const Color(0xFF15803D),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (data.dataFetchingStatus == 1) {
      return const SizedBox.shrink();
    }

    final bool isSyncing = data.dataFetchingStatus == 2;
    final Color bgColor =
        isSyncing ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2);
    final Color borderColor =
        isSyncing ? const Color(0xFFFDE68A) : const Color(0xFFFECACA);
    final Color accentColor =
        isSyncing ? const Color(0xFFD97706) : const Color(0xFFDC2626);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(
            isSyncing ? Icons.sync_rounded : Icons.wifi_off_rounded,
            size: 20,
            color: accentColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSyncing ? 'Wait for live sync...' : 'Device is offline',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: isSyncing
                        ? const Color(0xFF92400E)
                        : const Color(0xFFB91C1C),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isSyncing
                      ? 'Fetching latest readings from your pump controller...'
                      : 'Showing the last readings received. Pump controls are off until it reconnects.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isSyncing
                        ? const Color(0xFFB45309)
                        : const Color(0xFF991B1B),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: isSyncing ? null : getLive,
            icon: Icon(Icons.refresh_rounded, size: 15, color: accentColor),
            label: Text(
              'Try again',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: accentColor,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              side: BorderSide(color: borderColor),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2A. DEVICE INFO CARD
  // ---------------------------------------------------------------------------
  Widget _buildDeviceInfoCard(PumpControllerData data) {
    final versionParts = data.version.toString().split(',');
    final cvsVersion =
        versionParts.isNotEmpty ? versionParts[0].trim() : '-';
    final mvsVersion =
        versionParts.length > 1 ? versionParts[1].trim() : cvsVersion;

    final int status = data.dataFetchingStatus;
    final String statusLabel =
        status == 1 ? 'Online' : (status == 2 ? 'Syncing' : 'Offline');
    final Color statusBg = status == 1
        ? const Color(0xFFDCFCE7)
        : (status == 2 ? const Color(0xFFFEF3C7) : const Color(0xFFFEE2E2));
    final Color statusFg = status == 1
        ? const Color(0xFF16A34A)
        : (status == 2 ? const Color(0xFFD97706) : const Color(0xFFDC2626));

    final int sigStrength =
        int.tryParse(data.signalStrength?.toString() ?? '0') ?? 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x05000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Device Thumbnail Box
              Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F4F1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SizedImageMedium(
                  imagePath:
                      'assets/Images/Png/${F.name.contains('oro') ? 'Oro' : F.name.contains('agritel') ? 'Agritel' : 'SmartComm'}/category_2.png',
                ),
              ),
              const SizedBox(width: 14),
              // Name, ID & Status pill
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.masterData.deviceName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    SelectableText(
                      widget.masterData.deviceId,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusFg,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: statusFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Signal Strength
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  getIcon(sigStrength),
                  const SizedBox(height: 2),
                  Text(
                    '${data.signalStrength ?? "0"}%',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Controller & Modem Firmware Row
          Row(
            children: [
              Expanded(
                child: _buildFirmwareTile(
                  'Controller firmware (CVS)',
                  cvsVersion,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildFirmwareTile(
                  'Modem firmware (MVS)',
                  mvsVersion,
                ),
              ),
            ],
          ),

          if (data.energyParameters != null &&
              data.energyParameters.toString().trim().isNotEmpty &&
              data.energyParameters.toString().contains(',')) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildFirmwareTile(
                    'Instant Energy',
                    data.energyParameters.toString().split(',')[0].trim(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildFirmwareTile(
                    'Cumulative Energy',
                    data.energyParameters.toString().split(',')[1].trim(),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFirmwareTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            value.isNotEmpty ? value : '-',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2B. POWER SUPPLY CARD
  // ---------------------------------------------------------------------------
  Widget _buildPowerSupplyCard(PumpControllerData data, {required bool isWide}) {
    final List<String> voltage = data.voltage.toString().split(',');
    final List<String> powerFactor =
        data.powerFactor != null ? data.powerFactor.toString().split(',') : [];
    final List<String> power =
        data.power != null ? data.power.toString().split(',') : [];

    final double vR = _at(voltage, 0);
    final double vY = _at(voltage, 1);
    final double vB = _at(voltage, 2);
    final bool allAbove300 = vR > 300 && vY > 300 && vB > 300;
    final bool anyAbove300 = vR > 300 || vY > 300 || vB > 300;

    final bool isSinglePhase =
        AppConstants.singlePhaseWlcModelList.contains(widget.masterData.modelId);
    final bool isPumpValveSinglePhase =
        AppConstants.pumpWithValveModelList.contains(widget.masterData.modelId) &&
            data.pumps.any((p) => p is PumpValveModel) &&
            (data.pumps.firstWhere((p) => p is PumpValveModel) as PumpValveModel)
                    .phaseType ==
                "1";

    // Build per-phase display details matching old voltage mode rules
    final List<String> primaryLabels;
    final List<String> primarySubtitles;
    final List<String> primaryValues;
    final List<String> secondaryLabel;
    final List<String> secondaryValue;

    if (F.name.contains('oro') || F.name.contains('agritel')) {
      if (!allAbove300) {
        primaryLabels = ['R phase', 'Y phase', 'B phase'];
        primarySubtitles = [
          'RN · phase to neutral',
          'YN · phase to neutral',
          'BN · phase to neutral',
        ];
        primaryValues = [
          vR.toStringAsFixed(0),
          vY.toStringAsFixed(0),
          vB.toStringAsFixed(0),
        ];
      } else {
        primaryLabels = ['R phase', 'Y phase', 'B phase'];
        primarySubtitles = [
          'RY · line to line',
          'YB · line to line',
          'BR · line to line',
        ];
        primaryValues = [
          vR.toStringAsFixed(0),
          vY.toStringAsFixed(0),
          vB.toStringAsFixed(0),
        ];
      }

      if (data.power != null) {
        secondaryLabel = ['RP', 'YP', 'BP'];
        secondaryValue = [
          _at(power, 0).toStringAsFixed(0),
          _at(power, 1).toStringAsFixed(0),
          _at(power, 2).toStringAsFixed(0),
        ];
      } else {
        secondaryLabel = ['RY line', 'YB line', 'BR line'];
        secondaryValue = allAbove300
            ? [
                '${vR.toStringAsFixed(0)} V',
                '${vY.toStringAsFixed(0)} V',
                '${vB.toStringAsFixed(0)} V',
              ]
            : [
                '${calculatePhToPh(vR, vY)} V',
                '${calculatePhToPh(vY, vB)} V',
                '${calculatePhToPh(vB, vR)} V',
              ];
      }
    } else {
      primaryLabels = ['R phase', 'Y phase', 'B phase'];
      primarySubtitles = !anyAbove300
          ? [
              'RN · phase to neutral',
              'YN · phase to neutral',
              'BN · phase to neutral',
            ]
          : ['RY · line to line', 'YB · line to line', 'BR · line to line'];
      primaryValues = [
        vR.toStringAsFixed(0),
        vY.toStringAsFixed(0),
        vB.toStringAsFixed(0),
      ];
      secondaryLabel = ['RY line', 'YB line', 'BR line'];
      secondaryValue = !anyAbove300
          ? [
              '${calculatePhToPh(vR, vY)} V',
              '${calculatePhToPh(vY, vB)} V',
              '${calculatePhToPh(vB, vR)} V',
            ]
          : [
              '${vR.toStringAsFixed(0)} V',
              '${vY.toStringAsFixed(0)} V',
              '${vB.toStringAsFixed(0)} V',
            ];
    }

    final List<String?> pfValues = data.powerFactor != null
        ? [
            'RPF ${_fmt(_at(powerFactor, 0))}',
            'YPF ${_fmt(_at(powerFactor, 1))}',
            'BPF ${_fmt(_at(powerFactor, 2))}',
          ]
        : [null, null, null];

    final double avgV = (vR + vY + vB) / 3.0;
    final double maxDev = [
      (vR - avgV).abs(),
      (vY - avgV).abs(),
      (vB - avgV).abs(),
    ].reduce(max);
    final double imbalancePct = avgV > 0 ? (maxDev / avgV) * 100.0 : 0.0;

    final phaseCards = List.generate(isSinglePhase ? 1 : 3, (i) {
      final Color bg = [
        const Color(0xFFFEF2F2),
        const Color(0xFFFEF9C3),
        const Color(0xFFEFF6FF),
      ][i];
      final Color border = [
        const Color(0xFFFECACA),
        const Color(0xFFFDE68A),
        const Color(0xFFBFDBFE),
      ][i];
      final Color badgeColor = [
        const Color(0xFFDC2626),
        const Color(0xFFD97706),
        const Color(0xFF2563EB),
      ][i];
      final String letter = ['R', 'Y', 'B'][i];

      return _buildPhaseVoltageCard(
        letter: letter,
        phaseLabel: primaryLabels[i],
        voltageVal: primaryValues[i],
        subtitle: primarySubtitles[i],
        lineLabel: secondaryLabel[i],
        lineValue: secondaryValue[i],
        pfText: pfValues[i],
        bgColor: bg,
        borderColor: border,
        badgeColor: badgeColor,
      );
    });

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x05000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  size: 19,
                  color: Color(0xFF0F766E),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Power supply',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    (isSinglePhase || isPumpValveSinglePhase)
                        ? 'Single-phase voltage at the starter'
                        : '3-phase voltage at the starter',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (isPumpValveSinglePhase)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDFA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF99F6E4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'VOLTAGE : ',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                  Text(
                    '${_fmt(vR + vB)} V',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
            )
          else if (isWide && phaseCards.length > 1)
            Row(
              children: [
                for (int i = 0; i < phaseCards.length; i++) ...[
                  Expanded(child: phaseCards[i]),
                  if (i < phaseCards.length - 1) const SizedBox(width: 12),
                ],
              ],
            )
          else
            Column(
              children: [
                for (int i = 0; i < phaseCards.length; i++) ...[
                  phaseCards[i],
                  if (i < phaseCards.length - 1) const SizedBox(height: 10),
                ],
              ],
            ),

          if (!isSinglePhase && !isPumpValveSinglePhase) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Text(
                  'Average phase voltage ',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
                Text(
                  '${avgV.toStringAsFixed(0)} V',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(width: 18),
                const Text(
                  'Imbalance ',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                ),
                Text(
                  '${imbalancePct.toStringAsFixed(1)}%',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhaseVoltageCard({
    required String letter,
    required String phaseLabel,
    required String voltageVal,
    required String subtitle,
    required String lineLabel,
    required String lineValue,
    String? pfText,
    required Color bgColor,
    required Color borderColor,
    required Color badgeColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  letter,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                phaseLabel,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: badgeColor,
                ),
              ),
              if (pfText != null) ...[
                const Spacer(),
                Text(
                  pfText,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: badgeColor,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: voltageVal,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const TextSpan(
                  text: ' V',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 10),
          // Dotted horizontal divider
          SizedBox(
            width: double.infinity,
            height: 1,
            child: CustomPaint(
              painter: _DottedLinePainter(color: borderColor),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                lineLabel,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Text(
                lineValue,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Icon getIcon(int value) {
    Color iconColor;
    IconData iconData;

    if (value >= 10 && value <= 30) {
      iconData = MdiIcons.signalCellular1;
      iconColor = Colors.orange;
    } else if (value > 30 && value <= 70) {
      iconData = MdiIcons.signalCellular2;
      iconColor = Colors.orange;
    } else if (value > 70 && value <= 100) {
      iconData = MdiIcons.signalCellular3;
      iconColor = Colors.green;
    } else {
      iconData = MdiIcons.signalOff;
      iconColor = Colors.redAccent;
    }

    return Icon(iconData, color: iconColor, size: 22);
  }

  String calculatePhToPh(double val1, double val2) {
    double tpc = val1 * val1 + val2 * val2 + val1 * val2;
    return sqrt(tpc).toStringAsFixed(0);
  }

  // ---------------------------------------------------------------------------
  // 3. PUMP DETAILS CARD (NEW UI + ALL OLD CONTROL & SENSOR LOGIC)
  // ---------------------------------------------------------------------------
  Widget buildNewPumpDetails({
    required int index,
    required PumpControllerData pumpData,
  }) {
    final pumps = widget.masterData.configObjects
        .where((e) => e.objectId == 5)
        .toList();
    final String pumpName =
        index < pumps.length ? pumps[index].name : 'Pump ${index + 1}';

    final pumpItem = pumpData.pumps[index];
    if (![0, 30, 31].contains(pumpItem.reasonCode) &&
        pumpItem.reason.contains('off') &&
        !pumpItem.reason.contains('auto mobile key')) {
      pumpItem.status = 3;
    }
    if (pumpData.dataFetchingStatus != 1) {
      pumpItem.reasonCode = 100;
      pumpItem.status = 0;
    }

    _formattedTime = pumpItem.onDelayTimer;
    final voltageTripCondition = [3, 4, 5].contains(pumpItem.reasonCode);
    final currentTripCondition = [8, 9, 10].contains(pumpItem.reasonCode);
    final pressureTripCondition = [41, 42].contains(pumpItem.reasonCode);
    final phase = pumpItem.phase;
    final otherTripCondition = [13, 14, 1, 2].contains(pumpItem.reasonCode);
    final tripCondition = voltageTripCondition ||
        currentTripCondition ||
        otherTripCondition ||
        pressureTripCondition;
    final remainingTimeCondition = mqttService.isConnected &&
        (pumpItem.maximumRunTimeRemaining != "00:00:00" &&
            pumpItem.maximumRunTimeRemaining != "") &&
        !tripCondition &&
        (pumpItem.status == 1);
    final cyclicOnDelayCondition = pumpData.dataFetchingStatus == 1 &&
        (pumpItem.cyclicOnDelay != "00:00:00" &&
            pumpItem.cyclicOnDelay != "") &&
        pumpItem.status == 1 &&
        !tripCondition;
    final cyclicOffDelayCondition = pumpData.dataFetchingStatus == 1 &&
        (pumpItem.cyclicOffDelay != "00:00:00" &&
            pumpItem.cyclicOffDelay != "") &&
        [0, 3].contains(pumpItem.status) &&
        [30, 11].contains(pumpItem.reasonCode);

    const excludedReasons = [0, 30, 31, 32, 40, 100];
    const allowedResetModelIds = [48, 49, 52, 53, 54, 55];
    final showResetButton = !excludedReasons.contains(pumpItem.reasonCode) &&
        allowedResetModelIds.contains(widget.masterData.modelId);

    final bool reasonIsOn = _reasonIsOn(pumpItem);
    final Color reasonColor =
        reasonIsOn ? const Color(0xFF15803D) : const Color(0xFFDC2626);
    final Color reasonBgColor =
        reasonIsOn ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2);
    final String reasonText = pumpItem.reasonCode == 0
        ? (pumpItem.status == 1
            ? "Turned on through the mobile"
            : "Turned off through the mobile")
        : pumpItem.reason.toString();
    final bool showReason =
        ![30, 31, 100].contains(pumpItem.reasonCode) &&
            reasonText.trim().isNotEmpty;

    final int pStatus = pumpItem.status;
    final String statusText = pStatus == 1
        ? 'Running'
        : (pStatus == 3 ? 'Fault' : (pStatus == 2 ? 'Waiting' : 'Stopped'));
    final Color statusBg = pStatus == 1
        ? const Color(0xFFDCFCE7)
        : (pStatus == 3
            ? const Color(0xFFFEE2E2)
            : (pStatus == 2
                ? const Color(0xFFFEF3C7)
                : const Color(0xFFF1F5F9)));
    final Color statusFg = pStatus == 1
        ? const Color(0xFF16A34A)
        : (pStatus == 3
            ? const Color(0xFFDC2626)
            : (pStatus == 2
                ? const Color(0xFFD97706)
                : const Color(0xFF64748B)));

    // Resolve motor current bars matching old logic
    final bool isPumpValveSinglePhase =
        AppConstants.pumpWithValveModelList.contains(widget.masterData.modelId) &&
            pumpData.pumps.any((p) => p is PumpValveModel) &&
            (pumpData.pumps.firstWhere((p) => p is PumpValveModel)
                        as PumpValveModel)
                    .phaseType ==
                "1";
    final int totalPumps = int.tryParse(pumpData.numberOfPumps) ?? 1;
    final List<Map<String, dynamic>> currentEntries = [];

    if (!isPumpValveSinglePhase) {
      if (AppConstants.singlePhaseWlcModelList
          .contains(widget.masterData.modelId)) {
        currentEntries.add({
          'label': 'BC - motor current',
          'value': _currentAt(pumpData, 0),
          'bg': const Color(0xFFEFF6FF),
          'fg': const Color(0xFF2563EB),
        });
      } else if (totalPumps == 1) {
        final count =
            min(3, pumpData.current.toString().split(',').length);
        for (int i = 0; i < count; i++) {
          currentEntries.add({
            'label': ['RC - motor current', 'YC - motor current', 'BC - motor current'][i],
            'value': _currentAt(pumpData, i),
            'bg': [
              const Color(0xFFFEE2E2),
              const Color(0xFFFEF3C7),
              const Color(0xFFDBEAFE),
            ][i],
            'fg': [
              const Color(0xFFDC2626),
              const Color(0xFFD97706),
              const Color(0xFF2563EB),
            ][i],
          });
        }
      } else if (totalPumps == 2 && index == 0) {
        currentEntries.add({
          'label': 'RC - motor current',
          'value': _currentAt(pumpData, 0),
          'bg': const Color(0xFFFEE2E2),
          'fg': const Color(0xFFDC2626),
        });
      } else if (totalPumps == 2 && index == 1) {
        currentEntries.add({
          'label': 'YC - motor current',
          'value': _currentAt(pumpData, 1),
          'bg': const Color(0xFFFEF3C7),
          'fg': const Color(0xFFD97706),
        });
      } else if (totalPumps == 3 && index == 0) {
        currentEntries.add({
          'label': 'RC - motor current',
          'value': _currentAt(pumpData, 0),
          'bg': const Color(0xFFFEE2E2),
          'fg': const Color(0xFFDC2626),
        });
      } else if (totalPumps == 3 && index == 1) {
        currentEntries.add({
          'label': 'YC - motor current',
          'value': _currentAt(pumpData, 1),
          'bg': const Color(0xFFFEF3C7),
          'fg': const Color(0xFFD97706),
        });
      } else if (totalPumps == 3 && index == 2) {
        currentEntries.add({
          'label': 'BC - motor current',
          'value': _currentAt(pumpData, -1),
          'bg': const Color(0xFFDBEAFE),
          'fg': const Color(0xFF2563EB),
        });
      }
    } else {
      currentEntries.add({
        'label': 'CT - motor current',
        'value': _currentAt(pumpData, 2),
        'bg': const Color(0xFFF0FDFA),
        'fg': const Color(0xFF0F766E),
      });
    }

    final bool hasWaterMeter = pumpItem.waterMeter != "-";
    final bool hasLevel = pumpItem.level.toString().split(',')[0] != "-";
    final bool hasPressure = pumpItem.pressure != "-";
    final bool hasFloat = pumpItem.float.split(':').any((e) => e != "-");

    final bool isWlc =
        AppConstants.wlcModelList.contains(widget.masterData.modelId);
    final bool isAutoMode =
        pumpData.manualMode.toUpperCase() == '1' ||
            pumpData.manualMode.toUpperCase() == 'AUTO';
    final bool isControlDisabled =
        (isWlc && isAutoMode) || pumpData.dataFetchingStatus != 1;

    final String helperMessage = pumpData.dataFetchingStatus != 1
        ? 'Controls are off while the device is offline.'
        : (isWlc && isAutoMode)
            ? 'Controls are off while in Auto Mode.'
            : (showReason ? reasonText : 'Ready for manual control.');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x05000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Icon + Pump Name + Reset button + Status Badge
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.access_time_rounded,
                  size: 17,
                  color: Color(0xFF0F766E),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  pumpName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (showResetButton) ...[
                InkWell(
                  onTap: pumpData.dataFetchingStatus == 1
                      ? () async {
                          String payLoadFinal =
                              jsonEncode({"sentSms": "RESET"});
                          var data = {
                            "userId": widget.customerId,
                            "controllerId": widget.masterData.controllerId,
                            "data": payLoadFinal,
                            "messageStatus": "$pumpName Reset Manually",
                            "createUser": widget.userId,
                            "hardware": payLoadFinal,
                          };
                          await mqttService.topicToPublishAndItsMessage(
                            payLoadFinal,
                            "${Environment.mqttPublishTopic}/${widget.masterData.deviceId}",
                          );
                          await repository.sendManualOperationToServer(data);
                          if (mounted) {
                            GlobalSnackBar.show(
                                context, 'Reset command sent successfully', 200);
                          }
                          await Future.delayed(const Duration(seconds: 2));
                          liveRequest();
                        }
                      : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: const Text(
                      'RESET',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFDC2626),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusFg,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: statusFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (pumpItem.reasonCode != 30 &&
              pumpItem.reasonCode != 31 &&
              (voltageTripCondition ||
                  currentTripCondition ||
                  pressureTripCondition)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
                    decoration: BoxDecoration(
                      color: reasonBgColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'SET ${!pressureTripCondition ? (voltageTripCondition ? (phase == 1 ? "RY" : phase == 2 ? "YB" : "BR") : (phase == 1 ? "RC" : phase == 2 ? "YC" : "BC")) : ''} : ${pumpItem.set}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
                    decoration: BoxDecoration(
                      color: reasonBgColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'ACT ${!pressureTripCondition ? (voltageTripCondition ? (phase == 1 ? "RY" : phase == 2 ? "YB" : "BR") : (phase == 1 ? "RC" : phase == 2 ? "YC" : "BC")) : ''} : ${pumpItem.actual}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 14),

          // Middle Body: Pump Image + Start/Stop + Current Bar(s)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Motor Visual Box
              Container(
                width: 92,
                height: 98,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Image.asset(
                      pStatus == 1
                          ? 'assets/gif/runningmotor.gif'
                          : pStatus == 3
                              ? 'assets/png/faultmotor.png'
                              : pStatus == 2
                                  ? 'assets/png/readymotor.png'
                                  : 'assets/png/idealmotor.png',
                      fit: BoxFit.contain,
                    ),
                    if (pumpItem.onDelayLeft != "00:00:00" &&
                        pumpData.dataFetchingStatus == 1 &&
                        pumpItem.reasonCode != 30)
                      Positioned(
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 2, horizontal: 6),
                          decoration: BoxDecoration(
                            color: Colors.black87,
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: CountdownTimerWidget(
                            initialSeconds:
                                Constants.parseTime(_formattedTime).inSeconds,
                            fontColor: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // Controls & Current Column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildModernPumpActionButton(
                            label: 'Start',
                            icon: Icons.play_arrow_rounded,
                            activeColor: const Color(0xFF10B981),
                            isDisabled: isControlDisabled,
                            onTap: () => _sendPumpCommand(
                              pumpData: pumpData,
                              index: index,
                              command: 'on',
                              label: 'ON',
                              delay: Constants.parseTime(pumpItem.onDelayTimer)
                                      .inSeconds +
                                  3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildModernPumpActionButton(
                            label: 'Stop',
                            icon: Icons.stop_rounded,
                            activeColor: const Color(0xFFEF4444),
                            isDisabled: isControlDisabled,
                            onTap: () => _sendPumpCommand(
                              pumpData: pumpData,
                              index: index,
                              command: 'off',
                              label: 'OFF',
                              delay: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      helperMessage,
                      style: TextStyle(
                        fontSize: 11,
                        color: (showReason && !isControlDisabled)
                            ? reasonColor
                            : const Color(0xFF64748B),
                        fontWeight: (showReason && !isControlDisabled)
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    for (int c = 0; c < currentEntries.length; c++) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: currentEntries[c]['bg'] as Color,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Text(
                              currentEntries[c]['label'] as String,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: currentEntries[c]['fg'] as Color,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              currentEntries[c]['value'] as String,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: currentEntries[c]['fg'] as Color,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (c < currentEntries.length - 1)
                        const SizedBox(height: 6),
                    ],
                  ],
                ),
              ),
            ],
          ),

          // Optional Countdown Timers Row
          if ((pumpItem.reasonCode == 8 &&
                  pumpItem.dryRunRestartTimeRemaining != "" &&
                  pumpItem.dryRunRestartTimeRemaining != "00:00:00") ||
              remainingTimeCondition ||
              ((cyclicOffDelayCondition || cyclicOnDelayCondition) &&
                  pumpData.dataFetchingStatus == 1)) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (pumpItem.reasonCode == 8 &&
                    pumpItem.dryRunRestartTimeRemaining != "" &&
                    pumpItem.dryRunRestartTimeRemaining != "00:00:00")
                  Expanded(
                    child: _buildCountdownColumn(
                      title: "Dry run Restart Remaining",
                      gradient: AppProperties.linearGradientLeading2,
                      initialSeconds:
                          Constants.parseTime(pumpItem.dryRunRestartTimeRemaining)
                              .inSeconds,
                    ),
                  ),
                if (remainingTimeCondition)
                  Expanded(
                    child: _buildCountdownColumn(
                      title: "Max runtime Remaining",
                      gradient: AppProperties.linearGradientLeading2,
                      initialSeconds:
                          Constants.parseTime(pumpItem.maximumRunTimeRemaining)
                              .inSeconds,
                    ),
                  ),
                if ((cyclicOffDelayCondition || cyclicOnDelayCondition) &&
                    pumpData.dataFetchingStatus == 1)
                  Expanded(
                    child: _buildCountdownColumn(
                      title: cyclicOffDelayCondition
                          ? "Cyclic off delay Remaining"
                          : "Cyclic on delay Remaining",
                      gradient: cyclicOffDelayCondition
                          ? AppProperties.redLinearGradientLeading
                          : AppProperties.greenLinearGradientLeading,
                      initialSeconds: Constants.parseTime(
                        cyclicOffDelayCondition
                            ? pumpItem.cyclicOffDelay
                            : pumpItem.cyclicOnDelay,
                      ).inSeconds,
                    ),
                  ),
              ],
            ),
          ],

          const SizedBox(height: 14),

          // Bottom Water Meter / Level / Pressure / Floats
          if (hasWaterMeter)
            _buildWaterMeterCard(pumpItem)
          else if (!hasLevel && !hasPressure && !hasFloat)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 16, color: Color(0xFF64748B)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No water meter readings for this pump.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (hasLevel || hasPressure || hasFloat) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 10,
                alignment: WrapAlignment.spaceEvenly,
                children: [
                  if (hasLevel)
                    _buildPumpDetailColumn(
                      title: "Level",
                      content: WaveView(
                        percentageValue:
                            pumpItem.level.toString().split(',')[1] != '-'
                                ? double.tryParse(
                                        pumpItem.level.toString().split(',')[1]) ??
                                    0
                                : 0,
                        width: 60,
                        borderRadius: 12,
                      ),
                      icon: Icons.propane_tank,
                      footer1:
                          "${((num.tryParse(pumpItem.level.toString().split(',')[0]) ?? 0) * 3.2808399).toStringAsFixed(2)} feet",
                      footer2: '',
                      condition: false,
                    ),
                  if (hasPressure)
                    _buildPumpDetailColumn(
                      title: "Pressure",
                      content: SizedBox(
                        height: 90,
                        width: 110,
                        child: CustomGauge(
                          currentValue:
                              double.tryParse(pumpItem.pressure.toString()) ?? 0,
                          maxValue: 15,
                        ),
                      ),
                      icon: MdiIcons.carBrakeLowPressure,
                      footer1: "${pumpItem.pressure} bar",
                      footer2: '',
                      condition: false,
                    ),
                  if (hasFloat)
                    for (var i = 0; i < pumpItem.float.split(':').length; i++)
                      if (pumpItem.float.split(':')[i] != "-")
                        _buildColumn(
                          title1: i == 0
                              ? "Sump Bottom Float"
                              : i == 1
                                  ? "Sump Top Float"
                                  : i == 2
                                      ? "Tank Bottom Float"
                                      : i == 3
                                          ? "Tank Top Float"
                                          : "Unknown",
                          value1: pumpItem.float.split(':')[i].toString() == "1"
                              ? "High"
                              : "Low",
                          icon: MdiIcons.formatFloatCenter,
                          color: const Color(0xffb6f6e5),
                        ),
                ],
              ),
            ),
          ],

          if (AppConstants.wlcModelList.contains(widget.masterData.modelId)) ...[
            const SizedBox(height: 12),
            buildModeCard(
              context: context,
              modeStatus: pumpData.manualMode,
              isLoading: false,
              pumpName: pumpName,
              onModeSelected: (PumpMode selectedMode) async {
                String payLoadFinal =
                    '*${jsonEncode({"sentSms": "MANUAL${selectedMode.statusCode}"})}#';

                var data = {
                  "userId": widget.customerId,
                  "controllerId": widget.masterData.controllerId,
                  "data": payLoadFinal,
                  "messageStatus":
                      "$pumpName Mode set to ${selectedMode.label}",
                  "createUser": widget.userId,
                  "hardware": payLoadFinal,
                };

                await context.read<CommunicationService>().sendCommand(
                      serverMsg: '',
                      payload: payLoadFinal,
                    );
                await repository.sendManualOperationToServer(data);

                if (mounted) {
                  GlobalSnackBar.show(
                    context,
                    '${selectedMode.label} set successfully',
                    200,
                  );
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModernPumpActionButton({
    required String label,
    required IconData icon,
    required Color activeColor,
    required bool isDisabled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: isDisabled ? null : onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: isDisabled ? const Color(0xFFF1F5F9) : activeColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDisabled ? const Color(0xFFE2E8F0) : activeColor,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: isDisabled ? const Color(0xFF94A3B8) : Colors.white,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: isDisabled ? const Color(0xFF64748B) : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendPumpCommand({
    required PumpControllerData pumpData,
    required int index,
    required String command,
    required String label,
    required int delay,
  }) async {
    final bool isWlc =
        AppConstants.wlcModelList.contains(widget.masterData.modelId);
    setState(() => pumpData.pumps[index].status = 2);
    final data = {
      "userId": widget.customerId,
      "controllerId": widget.masterData.controllerId,
      "data": {"sentSms": "motor${index + 1}$command"},
      "messageStatus": "Motor${index + 1} $label",
      "createUser": widget.userId,
      "hardware": {"sentSms": "motor${index + 1}$command"},
    };
    final payload = {"sentSms": "motor${index + 1}$command"};
    final normalCommand = jsonEncode(payload);
    final String wlcCommand = '*$normalCommand#';
    final result = await context.read<CommunicationService>().sendCommand(
          serverMsg: '',
          payload: isWlc ? wlcCommand : normalCommand,
        );
    debugPrint("motor on/off result => $result");
    await repository.sendManualOperationToServer(data);
    await Future.delayed(Duration(seconds: delay));
    liveRequest();
  }

  String _formatIndianInt(int val) {
    final s = val.abs().toString();
    final prefix = val < 0 ? '-' : '';
    if (s.length <= 3) return '$prefix$s';
    final last3 = s.substring(s.length - 3);
    final rest = s.substring(0, s.length - 3);
    final rev = rest.split('').reversed.join();
    final grouped = rev.replaceAllMapped(RegExp(r'.{2}'), (m) => '${m.group(0)},');
    final head = grouped.split('').reversed.join();
    final cleanHead = head.startsWith(',') ? head.substring(1) : head;
    return '$prefix$cleanHead,$last3';
  }

  Widget _buildWaterMeterCard(IndividualPumpData pumpItem) {
    final double flowRate =
        double.tryParse(pumpItem.waterMeter.toString().trim()) ?? 0.0;
    final String rawCum =
        pumpItem.cumulativeFlow.toString().replaceAll(',', '').trim();
    final double? cumVal = double.tryParse(rawCum);
    final String formattedLiters = cumVal != null
        ? _formatIndianInt(cumVal.round())
        : pumpItem.cumulativeFlow.toString();
    final String klStr =
        cumVal != null ? '≈ ${(cumVal / 1000).round()} kL' : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.water_drop_outlined,
                        size: 13, color: Color(0xFF475569)),
                    SizedBox(width: 5),
                    Text(
                      'WATER METER',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Flow rate now',
                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 1),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: flowRate.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const TextSpan(
                        text: ' L/s',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Total water pumped',
                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 1),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: formattedLiters,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const TextSpan(
                        text: ' L',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (klStr.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    klStr,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 140,
            height: 92,
            child: SfRadialGauge(
              axes: [
                RadialAxis(
                  minimum: 0,
                  maximum: 100,
                  startAngle: 180,
                  endAngle: 0,
                  showTicks: false,
                  interval: 50,
                  radiusFactor: 0.95,
                  axisLabelStyle: const GaugeTextStyle(
                    fontSize: 9.5,
                    color: Color(0xFF64748B),
                  ),
                  labelOffset: 10,
                  axisLineStyle: const AxisLineStyle(
                    thickness: 0.25,
                    thicknessUnit: GaugeSizeUnit.factor,
                    cornerStyle: CornerStyle.bothCurve,
                    color: Color(0xFFE2E8F0),
                  ),
                  pointers: [
                    const RangePointer(
                      value: 100.0,
                      width: 0.25,
                      sizeUnit: GaugeSizeUnit.factor,
                      cornerStyle: CornerStyle.bothCurve,
                      gradient: SweepGradient(
                        colors: [
                          Color(0xFF5CE1B5),
                          Color(0xFFF6AD55),
                          Color(0xFFEF6C57),
                        ],
                        stops: [0.0, 0.55, 1.0],
                      ),
                    ),
                    NeedlePointer(
                      value: flowRate.clamp(0.0, 100.0),
                      needleLength: 0.65,
                      needleStartWidth: 1.5,
                      needleEndWidth: 2.5,
                      needleColor: const Color(0xFF0F172A),
                      knobStyle: const KnobStyle(
                        knobRadius: 0.09,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLight(PumpValveModel pumpItem, PumpControllerData pumpData) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'Light',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const Spacer(),
              if (pumpData.dataFetchingStatus == 1)
                Text(
                  pumpItem.lightReason,
                  style: TextStyle(
                    color: pumpItem.lightReason.contains('ON')
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFDC2626),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Image.asset(
                pumpData.dataFetchingStatus == 1
                    ? pumpItem.light == "1"
                        ? "assets/gif/light on.gif"
                        : "assets/png/light off.png"
                    : "assets/png/light off.png",
                width: 72,
                height: 80,
              ),
              Row(
                children: [
                  BounceEffectButton(
                    label: "ON",
                    textColor: Colors.green,
                    onTap: pumpData.dataFetchingStatus == 1
                        ? () async {
                            setState(() => pumpItem.light = "2");
                            var data = {
                              "userId": widget.customerId,
                              "controllerId": widget.masterData.controllerId,
                              "data": {"sentSms": "lighton"},
                              "messageStatus": "Turned on light manually",
                              "createUser": widget.userId,
                              "hardware": {"sentSms": "lighton"},
                            };
                            await mqttService.topicToPublishAndItsMessage(
                              jsonEncode({"sentSms": "lighton"}),
                              "${Environment.mqttPublishTopic}/${widget.masterData.deviceId}",
                            );
                            await repository.sendManualOperationToServer(data);
                            await Future.delayed(const Duration(seconds: 2));
                            liveRequest();
                          }
                        : null,
                  ),
                  const SizedBox(width: 8),
                  BounceEffectButton(
                    label: "OFF",
                    textColor: Colors.red,
                    onTap: pumpData.dataFetchingStatus == 1
                        ? () async {
                            setState(() => pumpItem.light = "2");
                            var data = {
                              "userId": widget.customerId,
                              "controllerId": widget.masterData.controllerId,
                              "data": {"sentSms": "lightoff"},
                              "messageStatus": "Turned off light manually",
                              "createUser": widget.userId,
                              "hardware": {"sentSms": "lightoff"},
                            };
                            await mqttService.topicToPublishAndItsMessage(
                              jsonEncode({"sentSms": "lightoff"}),
                              "${Environment.mqttPublishTopic}/${widget.masterData.deviceId}",
                            );
                            await repository.sendManualOperationToServer(data);
                            await Future.delayed(const Duration(seconds: 2));
                            liveRequest();
                          }
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildColumn({
    required String title1,
    required String value1,
    IconData? icon,
    Color? color,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title1,
          style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 2),
        Text(
          value1,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }

  Widget _buildCountdownColumn({
    required String title,
    required Gradient gradient,
    required int initialSeconds,
  }) {
    return Column(
      key: ValueKey('$title-$initialSeconds'),
      children: [
        Text(
          title.toUpperCase(),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
        ),
        const SizedBox(height: 4),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: CountdownTimerWidget(
            initialSeconds: initialSeconds,
            fontColor: const Color(0xFF0F172A),
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildPumpDetailColumn({
    required String title,
    required Widget content,
    required String footer1,
    required String footer2,
    required IconData icon,
    bool condition = true,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Color(0xFF475569),
          ),
        ),
        const SizedBox(height: 4),
        content,
        const SizedBox(height: 4),
        Text(
          footer1,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: Color(0xFF0F172A),
          ),
        ),
        if (footer2 != '')
          Text(
            footer2,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
      ],
    );
  }
}

class _DottedLinePainter extends CustomPainter {
  final Color color;
  const _DottedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const double dashWidth = 3;
    const double dashSpace = 3;
    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, 0),
        Offset(min(startX + dashWidth, size.width), 0),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DottedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}
