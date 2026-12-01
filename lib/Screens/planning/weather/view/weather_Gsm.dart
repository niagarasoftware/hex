import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../widgets/reusable_sensor_card.dart';

import '../../../../StateManagement/mqtt_payload_provider.dart';
import '../../../../services/mqtt_service.dart';
import '../../../../utils/environment.dart';
import '../weather_report_monthly.dart';

class WeatherGsm extends StatefulWidget {
  const WeatherGsm({
    super.key,
    required this.customerId,
    required this.controllerId,
    required this.deviceID,
    required this.jsondata,
  });

  final int customerId;
  final int controllerId;
  final String deviceID;
  final Map<String, dynamic> jsondata;

  @override
  State<WeatherGsm> createState() => _WeatherGsmState();
}

class _WeatherGsmState extends State<WeatherGsm> {
  final MqttService manager = MqttService();

  Timer? _autoRefreshTimer;

  int? _expandedSensorKey;

  final ScrollController _sensorScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _sensorScroll.dispose();
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  void _startAutoRefresh() {
    _autoRefreshTimer?.cancel();

    _autoRefreshTimer = Timer.periodic(
      const Duration(minutes: 1),
          (_) {
        if (mounted) _requestLiveData();
      },
    );
  }

  void _requestLiveData() {
    final payload = jsonEncode({
      'sentSms': '#live',
    });

    manager.topicToPublishAndItsMessage(
      payload,
      '${Environment.mqttPublishTopic}/${widget.deviceID}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final mqttPayloadProvider =
    Provider.of<MqttPayloadProvider>(context, listen: true);

    try {
      final responseData = widget.jsondata['data'] ?? widget.jsondata;

      final Map<String, dynamic> json = responseData is Map
          ? Map<String, dynamic>.from(responseData)
          : widget.jsondata;

      List masterList = [];

      if (json['master'] is List) {
        masterList = json['master'];
      } else if (json.containsKey('data') &&
          json['data'] is Map &&
          (json['data'] as Map)['master'] is List) {
        masterList = (json['data'] as Map)['master'];
      } else if (widget.jsondata['master'] is List) {
        masterList = widget.jsondata['master'];
      }

      Map<String, dynamic> selectedMaster = {};

      if (masterList.isNotEmpty) {
        selectedMaster = Map<String, dynamic>.from(
          masterList.firstWhere(
                (m) =>
            m is Map &&
                (m['controllerId']?.toString() ==
                    widget.controllerId.toString() ||
                    m['deviceName']?.toString() ==
                        widget.deviceID.toString() ||
                    m['deviceId']?.toString() ==
                        widget.deviceID.toString()),
            orElse: () => masterList.first,
          ),
        );
      } else {
        selectedMaster = json;
      }

      Map<String, dynamic> mqttData = {};

      if (mqttPayloadProvider.weatherGSMModelinstance.isNotEmpty) {
        try {
          final decoded =
          jsonDecode(mqttPayloadProvider.weatherGSMModelinstance);

          if (decoded is Map) {
            mqttData = Map<String, dynamic>.from(decoded);
          }
        } catch (_) {}
      }

      final weatherLive = mqttData.containsKey('weatherLive')
          ? _asMap(mqttData['weatherLive'])
          : mqttData.containsKey('cM') &&
          _asMap(mqttData['cM']).containsKey('weatherLive')
          ? _asMap(_asMap(mqttData['cM'])['weatherLive'])
          : _asMap(
          selectedMaster['weatherLive'] ?? json['weatherLive']);

      final cmMap =
      mqttData.containsKey('cM') ? _asMap(mqttData['cM']) : mqttData;

      final livePayload = cmMap['7901']?.toString() ??
          mqttData['7901']?.toString() ??
          '';

      final liveMap = mapBySNo(parseLive7901(livePayload));

      dynamic rawConfigObj = selectedMaster['configObject'];

      if (rawConfigObj == null && selectedMaster['config'] is Map) {
        rawConfigObj = selectedMaster['config']['configObject'];
      }

      rawConfigObj ??= json['configObject'];

      final configList = (rawConfigObj as List? ?? [])
          .whereType<Map>()
          .map(
            (item) => ConfigObject.fromJson(
          Map<String, dynamic>.from(item),
        ),
      )
          .toList();

      // Historical API values are preserved.
      final historicalController = _findHistoricalController(
        widget.jsondata,
        widget.controllerId,
        widget.deviceID,
      );

      final last7DaysStr =
          historicalController['last7Days']?.toString() ??
              selectedMaster['last7Days']?.toString() ??
              json['last7Days']?.toString() ??
              '';

      final last30DaysStr =
          historicalController['last30Days']?.toString() ??
              selectedMaster['last30Days']?.toString() ??
              json['last30Days']?.toString() ??
              '';

      final last7DaysMap = parsePeriodString(last7DaysStr);
      final last30DaysMap = parsePeriodString(last30DaysStr);

      final sensors = buildSensorList(
        configs: configList,
        liveMap: liveMap,
        last7DaysMap: last7DaysMap,
        last30DaysMap: last30DaysMap,
      );

      final time = mqttData['cT']?.toString() ??
          weatherLive['cT']?.toString() ??
          json['cT']?.toString() ??
          '';

      final date = mqttData['cD']?.toString() ??
          weatherLive['cD']?.toString() ??
          json['cD']?.toString() ??
          '';

      final dateTime = (date.isNotEmpty && time.isNotEmpty)
          ? '$date $time'
          : date.isNotEmpty
          ? date
          : time.isNotEmpty
          ? time
          : '--';

      return _buildDashboard(sensors, dateTime);
    } catch (error, stackTrace) {
      debugPrint('WeatherGsm error: $error');
      debugPrint('$stackTrace');

      return Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Text(
              'No weather data available\n$error',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 14,
              ),
            ),
          ),
        ),
      );
    }
  }

  String _normalizeSensorName(String name) {
    return name.toLowerCase().replaceAll('₂', '2').trim();
  }

  bool _isSummarySensor(SensorDisplayModel sensor) {
    final name = _normalizeSensorName(sensor.name);

    return name.contains('temperature') ||
        name.contains('humidity') ||
        name.contains('rain') ||
        name.contains('co2');
  }

  SensorDisplayModel? _findSensor(
      List<SensorDisplayModel> sensors,
      String keyword,
      ) {
    for (final sensor in sensors) {
      if (_normalizeSensorName(sensor.name).contains(keyword)) {
        return sensor;
      }
    }
    return null;
  }

  SensorDisplayModel? _findSpecialSensor(
      List<SensorDisplayModel> sensors,
      String keyword,
      ) {
    for (final sensor in sensors) {
      if (_normalizeSensorName(sensor.name).contains(keyword)) {
        return sensor;
      }
    }
    return null;
  }

  // Four summary cells.
  Widget _buildSummaryStrip(
      List<SensorDisplayModel> sensors,
      double width,
      ) {
    final temperature = _findSensor(sensors, 'temperature');
    final humidity = _findSensor(sensors, 'humidity');
    final rainfall = _findSensor(sensors, 'rain');
    final co2 = _findSensor(sensors, 'co2');

    final summaryItems = [
      _SummaryItem(
        title: 'Temperature',
        value: temperature?.value,
        unit: '°C',
        icon: Icons.thermostat_outlined,
      ),
      _SummaryItem(
        title: 'Humidity',
        value: humidity?.value,
        unit: '%',
        icon: Icons.water_drop_outlined,
      ),
      _SummaryItem(
        title: 'Rainfall',
        value: rainfall?.value,
        unit: 'mm',
        icon: Icons.cloud_outlined,
      ),
      _SummaryItem(
        title: 'CO₂',
        value: co2?.value,
        unit: 'ppm',
        icon: Icons.cloud_outlined,
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5EBF2)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B182B40),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: width < 760
          ? SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (int i = 0; i < summaryItems.length; i++) ...[
              SizedBox(
                width: 160,
                child: _buildSummaryCell(summaryItems[i]),
              ),
              if (i != summaryItems.length - 1)
                Container(
                  width: 1,
                  height: 44,
                  color: const Color(0xFFD6E0EC),
                ),
            ],
          ],
        ),
      )
          : Row(
        children: [
          for (int i = 0; i < summaryItems.length; i++) ...[
            Expanded(
              child: _buildSummaryCell(summaryItems[i]),
            ),
            if (i != summaryItems.length - 1)
              Container(
                width: 1,
                height: 44,
                color: const Color(0xFFD6E0EC),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCell(_SummaryItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            item.icon,
            size: 28,
            color: const Color(0xFF0B2948),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF405673),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        item.value == null
                            ? '--'
                            : item.value!.toStringAsFixed(2),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10243E),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        item.unit,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF10243E),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Sensor table on the left: Sensor | Current | Today's range | Status
  // (no group headers - just every sensor with its name and values)
  Widget _buildSensorList(List<SensorDisplayModel> sensors) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE0E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B182B40),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // TABLE HEADER
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 11,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F4F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Expanded(flex: 5, child: _HeaderCell('Sensor')),
                Expanded(flex: 4, child: _HeaderCell('Current')),
                Expanded(flex: 4, child: _HeaderCell('Today\'s range')),
                Expanded(flex: 3, child: _HeaderCell('Status')),
              ],
            ),
          ),
          const SizedBox(height: 4),

          if (sensors.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: Text('No sensors available'),
              ),
            )
          else
          // Only this box scrolls; the table header above stays fixed.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: (MediaQuery.of(context).size.height * 0.55)
                    .clamp(320.0, 560.0),
              ),
              child: ScrollbarTheme(
                data: ScrollbarThemeData(
                  thumbVisibility: WidgetStateProperty.all(true),
                  trackVisibility: WidgetStateProperty.all(true),
                  thickness: WidgetStateProperty.all(8),
                  radius: const Radius.circular(8),
                  thumbColor: WidgetStateProperty.all(
                    const Color(0xFF8FA6BF),
                  ),
                  trackColor: WidgetStateProperty.all(
                    const Color(0xFFEAF0F6),
                  ),
                  trackBorderColor: WidgetStateProperty.all(
                    Colors.transparent,
                  ),
                ),
                child: Scrollbar(
                  controller: _sensorScroll,
                  thumbVisibility: true,
                  trackVisibility: true,
                  interactive: true,
                  child: SingleChildScrollView(
                    controller: _sensorScroll,
                    padding: const EdgeInsets.only(right: 14),
                    child: Column(
                      children: [
                        for (int i = 0; i < sensors.length; i++) ...[
                          _buildSensorRow(sensors[i]),
                          if (i != sensors.length - 1)
                            const Divider(
                              height: 1,
                              color: Color(0xFFE4EAF0),
                            ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSensorRow(SensorDisplayModel sensor) {
    final unit = _unit(sensor.name);

    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          // Click a sensor -> its graph / report page opens
          onTap: () => _openReport(sensor),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 11,
            ),
            child: Row(
              children: [
                // SENSOR NAME
                Expanded(
                  flex: 5,
                  child: Row(
                    children: [
                      Icon(
                        _sensorIcon(sensor.name),
                        size: 20,
                        color: _sensorAccent(sensor.name),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          sensor.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF142238),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // CURRENT VALUE
                Expanded(
                  flex: 4,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          sensor.value.isFinite
                              ? sensor.value.toStringAsFixed(2)
                              : '--',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF10243E),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          unit,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF405673),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // TODAY'S RANGE
                Expanded(
                  flex: 4,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${sensor.min.toStringAsFixed(2)} – '
                          '${sensor.max.toStringAsFixed(2)} $unit',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF405673),
                      ),
                    ),
                  ),
                ),

                // STATUS
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _rightStatusBadge(sensor.status),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Wind direction panel on the right.
  Widget _buildWindDirectionPanel(SensorDisplayModel? sensor) {
    if (sensor == null) return const SizedBox.shrink();

    final angle = sensor.value.isFinite ? sensor.value : 0.0;

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: Material(
          color: const Color(0xFF15334D),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openReport(sensor),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.air,
                        color: Colors.white,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Wind direction',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // COMPASS
                      SizedBox(
                        width: 88,
                        height: 88,
                        child: CustomPaint(
                          painter: _WindCompassPainter(angle: angle),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        height: 56,
                        width: 1,
                        color: Colors.white24,
                      ),
                      const SizedBox(width: 10),

                      // DEGREE + DIRECTION NAME + STATUS
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${angle.toStringAsFixed(0)}° '
                                    '${windDirectionName(angle)}',
                                maxLines: 1,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            _windStatusBadge(sensor.status),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Light pill status badge used on the dark wind panel.
  Widget _windStatusBadge(int status) {
    final label = switch (status) {
      255 => 'Normal',
      1 => 'Alert',
      2 => 'Warning',
      3 => 'Attention',
      _ => 'Unknown',
    };

    final color = switch (status) {
      255 => const Color(0xFF15803D),
      1 => const Color(0xFFDC2626),
      2 => const Color(0xFFB45309),
      3 => const Color(0xFFEA580C),
      _ => const Color(0xFF64748B),
    };

    final fill = switch (status) {
      255 => const Color(0xFFD1FAE5),
      1 => const Color(0xFFFEE2E2),
      2 => const Color(0xFFFEF3C7),
      3 => const Color(0xFFFFE8C7),
      _ => const Color(0xFFE2E8F0),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 8, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // Leaf wetness panel on the right.
  Widget _buildLeafWetnessPanel(SensorDisplayModel? sensor) {
    if (sensor == null) return const SizedBox.shrink();

    final value = sensor.value.isFinite ? sensor.value : 0.0;

    String leafStatus;
    Color leafColor;

    if (value < 10) {
      leafStatus = 'Dry';
      leafColor = const Color(0xFF2563A6);
    } else if (value <= 30) {
      leafStatus = 'Slightly Wet';
      leafColor = const Color(0xFFD97706);
    } else {
      leafStatus = 'Wet';
      leafColor = const Color(0xFF15803D);
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 330),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openReport(sensor),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE0E8F0)),
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x0B182B40),
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.eco_outlined,
                        size: 20,
                        color: Color(0xFF0B2948),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Leaf wetness',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF10243E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2EDF8),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        leafStatus,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: leafColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1, color: Color(0xFFDCE5EF)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Wet duration',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF405673),
                          ),
                        ),
                      ),
                      Text(
                        sensor.wetHours != null &&
                            sensor.wetHours!.trim().isNotEmpty
                            ? '${sensor.wetHours!.trim().replaceFirst('.', ':')} hrs'
                            : '--',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10243E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1, color: Color(0xFFDCE5EF)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Sensor status',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF405673),
                          ),
                        ),
                      ),
                      _rightStatusBadge(sensor.status),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rightStatusBadge(int status) {
    final label = switch (status) {
      255 => 'Normal',
      1 => 'Alert',
      2 => 'Warning',
      3 => 'Attention',
      _ => 'Unknown',
    };

    final color = switch (status) {
      255 => const Color(0xFF15803D),
      1 => const Color(0xFFDC2626),
      2 => const Color(0xFFB45309),
      3 => const Color(0xFFEA580C),
      _ => const Color(0xFF64748B),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(.13),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 7, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard(
      List<SensorDisplayModel> sensors,
      String dateTime,
      ) {
    final ordered = _orderSensors(sensors);

    final windSensor = _findSpecialSensor(
      ordered,
      'wind direction',
    );

    final leafSensor = _findSpecialSensor(
      ordered,
      'leaf wetness',
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isWide = width >= 950;

        return RefreshIndicator(
          onRefresh: () async => _requestLiveData(),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              // HEADER
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.eco_outlined,
                        size: 26,
                        color: Color(0xFF0B2948),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Weather GSM',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0B2948),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD1FAE5),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.circle,
                              size: 8,
                              color: Colors.green,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'Live',
                              style: TextStyle(
                                color: Color(0xFF00852A),
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        height: 20,
                        width: 1,
                        color: Colors.blueGrey.shade300,
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Last updated: ',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF405673),
                            ),
                          ),
                          Text(
                            dateTime,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF10243E),
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Request live data',
                        onPressed: _requestLiveData,
                        icon: const Icon(Icons.refresh),
                        iconSize: 20,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // FOUR SUMMARY CELLS
              _buildSummaryStrip(sensors, width),

              const SizedBox(height: 14),

              // MAIN CONTENT
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildSensorList(
                        ordered.where((s) {
                          final n = _normalizeSensorName(s.name);
                          return !n.contains('wind direction') &&
                              !n.contains('leaf wetness');
                        }).toList(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 330,
                      child: Column(
                        children: [
                          if (windSensor != null)
                            _buildWindDirectionPanel(windSensor),
                          if (windSensor != null &&
                              leafSensor != null)
                            const SizedBox(height: 12),
                          if (leafSensor != null)
                            _buildLeafWetnessPanel(leafSensor),
                          if (windSensor == null &&
                              leafSensor == null)
                            const SizedBox.shrink(),
                        ],
                      ),
                    ),
                  ],
                )
              else ...[
                _buildSensorList(
                  ordered.where((s) {
                    final n = _normalizeSensorName(s.name);
                    return !n.contains('wind direction') &&
                        !n.contains('leaf wetness');
                  }).toList(),
                ),
                const SizedBox(height: 12),
                if (windSensor != null)
                  _buildWindDirectionPanel(windSensor),
                if (windSensor != null && leafSensor != null)
                  const SizedBox(height: 12),
                if (leafSensor != null)
                  _buildLeafWetnessPanel(leafSensor),
              ],
            ],
          ),
        );
      },
    );
  }

  List<SensorDisplayModel> _orderSensors(
      List<SensorDisplayModel> sensors,
      ) {
    final regular = sensors.where((sensor) {
      final name = _normalizeSensorName(sensor.name);

      return !name.contains('co2') &&
          !name.contains('rain') &&
          !name.contains('wind direction');
    });

    final special = sensors.where((sensor) {
      final name = _normalizeSensorName(sensor.name);

      return name.contains('co2') ||
          name.contains('rain') ||
          name.contains('wind direction');
    });

    return [...regular, ...special];
  }

  void _openReport(SensorDisplayModel sensor) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SensorHourlyReportPage(
          deviceSrNo: '1',
          sensorSrNo: sensor.sNo.toString(),
          sensorName: sensor.name,
          userId: widget.customerId.toString(),
          controllerId: widget.controllerId.toString(),
          unit: _unit(sensor.name),
        ),
      ),
    );
  }

  String _unit(String type) {
    final name = type.toLowerCase();

    if (name.contains('moisture')) return 'CB';
    if (name.contains('temperature')) return '°C';
    if (name.contains('humidity') || name.contains('leaf')) return '%';
    if (name.contains('co2')) return 'ppm';
    if (name.contains('direction')) return '°';
    if (name.contains('wind')) return 'km/h';
    if (name.contains('rain')) return 'mm';
    if (name.contains('lux')) return 'Lu';
    if (name.contains('ldr')) return 'Ω';

    return '';
  }

  IconData _sensorIcon(String type) {
    final n = type.toLowerCase();

    if (n.contains('direction')) return Icons.explore_outlined;
    if (n.contains('moisture')) return Icons.grass;
    if (n.contains('temperature')) return Icons.thermostat;
    if (n.contains('humidity') || n.contains('leaf')) {
      return Icons.water_drop_outlined;
    }
    if (n.contains('wind')) return Icons.air;
    if (n.contains('rain')) return Icons.water_drop;
    if (n.contains('lux') || n.contains('ldr')) {
      return Icons.wb_sunny_outlined;
    }
    if (n.contains('co2')) return Icons.cloud_outlined;

    return Icons.sensors;
  }

  Color _sensorAccent(String type) {
    final n = type.toLowerCase();

    if (n.contains('moisture')) {
      return const Color(0xFF159B74);
    }
    if (n.contains('temperature')) {
      return const Color(0xFFEA7845);
    }
    if (n.contains('wind')) {
      return const Color(0xFF3684D8);
    }
    if (n.contains('rain') || n.contains('humidity')) {
      return const Color(0xFF298BC8);
    }
    if (n.contains('lux')) {
      return const Color(0xFFE5A21D);
    }

    return const Color(0xFF6C7A89);
  }
}

class _SummaryItem {
  final String title;
  final double? value;
  final String unit;
  final IconData icon;

  const _SummaryItem({
    required this.title,
    required this.value,
    required this.unit,
    required this.icon,
  });
}

// Compass: ring + ticks + N/E/S/W + orange pointer + centre degree.
class _WindCompassPainter extends CustomPainter {
  final double angle;

  const _WindCompassPainter({required this.angle});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 2;

    // Outer ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = Colors.white,
    );

    // Tick marks
    final tickPaint = Paint()
      ..strokeWidth = 1.2
      ..color = Colors.white70;

    for (int deg = 0; deg < 360; deg += 5) {
      final major = deg % 30 == 0;
      final length = major ? 6.0 : 3.5;
      final a = (deg - 90) * math.pi / 180;
      final dir = Offset(math.cos(a), math.sin(a));

      canvas.drawLine(
        center + dir * radius,
        center + dir * (radius - length),
        tickPaint,
      );
    }

    // N / E / S / W
    void label(String text, double deg) {
      final a = (deg - 90) * math.pi / 180;
      final pos = center + Offset(math.cos(a), math.sin(a)) * (radius - 15);

      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    label('N', 0);
    label('E', 90);
    label('S', 180);
    label('W', 270);

    // Orange pointer (rotates with the wind angle)
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle * math.pi / 180);

    final arrow = Path()
      ..moveTo(0, -radius * 0.60)
      ..lineTo(-5, -radius * 0.30)
      ..lineTo(5, -radius * 0.30)
      ..close();

    canvas.drawPath(
      arrow,
      Paint()..color = const Color(0xFFF97316),
    );
    canvas.restore();

    // Centre circle with degree
    final centerRadius = radius * 0.27;

    canvas.drawCircle(
      center,
      centerRadius,
      Paint()..color = const Color(0xFF15334D),
    );
    canvas.drawCircle(
      center,
      centerRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white,
    );

    final degText = TextPainter(
      text: TextSpan(
        text: '${angle.toStringAsFixed(0)}°',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    degText.paint(
      canvas,
      center - Offset(degText.width / 2, degText.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _WindCompassPainter oldDelegate) =>
      oldDelegate.angle != angle;
}

// Table header label used in the sensor list.
class _HeaderCell extends StatelessWidget {
  final String text;

  const _HeaderCell(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: Color(0xFF10243E),
      ),
    );
  }
}

class LiveSensorValue {
  final double sNo;
  final double value;
  final int status;
  final double min;
  final double max;
  final double average;
  final String? wetHours;

  const LiveSensorValue({
    required this.sNo,
    required this.value,
    required this.status,
    required this.min,
    required this.max,
    required this.average,
    this.wetHours,
  });
}

class PeriodSensorValue {
  final double min;
  final double max;
  final double average;

  const PeriodSensorValue({
    required this.min,
    required this.max,
    required this.average,
  });

  static const empty = PeriodSensorValue(
    min: 0,
    max: 0,
    average: 0,
  );
}

class ConfigObject {
  final double sNo;
  final String name;
  final int objectId;

  const ConfigObject({
    required this.sNo,
    required this.name,
    required this.objectId,
  });

  factory ConfigObject.fromJson(Map<String, dynamic> json) {
    return ConfigObject(
      sNo: _toDouble(json['sNo']),
      name: json['name']?.toString() ?? '',
      objectId: _toInt(json['objectId']),
    );
  }
}

class SensorDisplayModel {
  final String name;
  final double sNo;
  final double value;
  final int status;

  final double min;
  final double max;
  final double average;

  final double last7DaysMin;
  final double last7DaysMax;
  final double last7DaysAverage;

  final double last30DaysMin;
  final double last30DaysMax;
  final double last30DaysAverage;

  final int objectId;
  final String? wetHours;

  const SensorDisplayModel({
    required this.name,
    required this.sNo,
    required this.value,
    required this.status,
    required this.min,
    required this.max,
    required this.average,
    required this.last7DaysMin,
    required this.last7DaysMax,
    required this.last7DaysAverage,
    required this.last30DaysMin,
    required this.last30DaysMax,
    required this.last30DaysAverage,
    required this.objectId,
    this.wetHours,
  });
}

Map<String, dynamic> _findHistoricalController(
    dynamic source,
    int controllerId,
    String deviceId,
    ) {
  final candidates = <Map<String, dynamic>>[];

  void visit(dynamic value) {
    if (value is List) {
      for (final item in value) {
        visit(item);
      }
      return;
    }

    if (value is! Map) return;

    final map = Map<String, dynamic>.from(value);

    if (map.containsKey('last7Days') ||
        map.containsKey('last30Days')) {
      candidates.add(map);
    }

    if (map.containsKey('data')) visit(map['data']);
    if (map.containsKey('master')) visit(map['master']);
  }

  visit(source);

  for (final item in candidates) {
    if (item['controllerId']?.toString() ==
        controllerId.toString()) {
      return item;
    }
  }

  for (final item in candidates) {
    if (item['deviceId']?.toString().trim().toLowerCase() ==
        deviceId.trim().toLowerCase()) {
      return item;
    }
  }

  if (candidates.length == 1) return candidates.first;

  debugPrint(
    'WeatherGsm: no matching historical controller '
        '(candidates: ${candidates.length})',
  );

  return <String, dynamic>{};
}

int _sensorKey(double sNo) => (sNo * 1000).round();

Map<int, PeriodSensorValue> parsePeriodString(String raw) {
  final result = <int, PeriodSensorValue>{};

  if (raw.isEmpty) return result;

  for (final record in raw.split('_')) {
    if (record.trim().isEmpty) continue;

    final fields = record.split(',');
    if (fields.length < 4) continue;

    final sNo = double.tryParse(fields[0].trim());
    if (sNo == null) continue;

    result[_sensorKey(sNo)] = PeriodSensorValue(
      min: double.tryParse(fields[1].trim()) ?? 0,
      max: double.tryParse(fields[2].trim()) ?? 0,
      average: double.tryParse(fields[3].trim()) ?? 0,
    );
  }

  return result;
}

Map<int, List<LiveSensorValue>> parseLive7901(String raw) {
  final result = <int, List<LiveSensorValue>>{};

  if (raw.isEmpty) return result;

  for (final part in raw.split(';')) {
    final colonIndex = part.indexOf(':');
    if (colonIndex == -1) continue;

    final header = part.substring(0, colonIndex);
    final payload = part.substring(colonIndex + 1);

    final serial = int.tryParse(header.split(',').first.trim());
    if (serial == null) continue;

    final sensors = <LiveSensorValue>[];

    for (final block in payload.split('_')) {
      final fields = block.split(',');
      if (fields.length < 5) continue;

      final sNo = double.tryParse(fields[0].trim());
      if (sNo == null) continue;

      sensors.add(
        LiveSensorValue(
          sNo: sNo,
          value: double.tryParse(fields[1].trim()) ?? 0,
          status: int.tryParse(fields[2].trim()) ?? 0,
          min: double.tryParse(fields[3].trim()) ?? 0,
          max: double.tryParse(fields[4].trim()) ?? 0,
          average: fields.length > 5
              ? double.tryParse(fields[5].trim()) ?? 0
              : 0,
          wetHours:
          fields.length > 6 && fields[6].trim().isNotEmpty
              ? fields[6].trim()
              : null,
        ),
      );
    }

    result[serial] = sensors;
  }

  return result;
}

Map<int, LiveSensorValue> mapBySNo(
    Map<int, List<LiveSensorValue>> liveData,
    ) {
  final result = <int, LiveSensorValue>{};

  for (final sensors in liveData.values) {
    for (final sensor in sensors) {
      result[_sensorKey(sensor.sNo)] = sensor;
    }
  }

  return result;
}

List<SensorDisplayModel> buildSensorList({
  required List<ConfigObject> configs,
  required Map<int, LiveSensorValue> liveMap,
  required Map<int, PeriodSensorValue> last7DaysMap,
  required Map<int, PeriodSensorValue> last30DaysMap,
}) {
  return configs.map((config) {
    final key = _sensorKey(config.sNo);

    final live = liveMap[key];
    final last7 = last7DaysMap[key] ?? PeriodSensorValue.empty;
    final last30 = last30DaysMap[key] ?? PeriodSensorValue.empty;

    return SensorDisplayModel(
      name: config.name,
      sNo: config.sNo,
      value: live?.value ?? 0,
      status: live?.status ?? 0,
      min: live?.min ?? 0,
      max: live?.max ?? 0,
      average: live?.average ?? 0,
      last7DaysMin: last7.min,
      last7DaysMax: last7.max,
      last7DaysAverage: last7.average,
      last30DaysMin: last30.min,
      last30DaysMax: last30.max,
      last30DaysAverage: last30.average,
      objectId: config.objectId,
      wetHours: live?.wetHours,
    );
  }).toList();
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);

  return <String, dynamic>{};
}

double _toDouble(dynamic value) {
  if (value is num) return value.toDouble();

  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int _toInt(dynamic value) {
  if (value is num) return value.toInt();

  return int.tryParse(value?.toString() ?? '') ?? 0;
}
