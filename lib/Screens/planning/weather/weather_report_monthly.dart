import 'dart:typed_data';
import 'package:excel/excel.dart';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart' hide Border;
import 'package:intl/intl.dart';
import 'package:flutter/painting.dart' as painting;

import 'package:hex/Screens/planning/weather/weather_report_model.dart';
import 'package:hex/Screens/planning/weather/weather_report_sensor_modelGsm.dart';
import 'package:hex/Screens/planning/weather/widgets/weather_excel_download_io.dart'
if (dart.library.html) 'package:hex/Screens/planning/weather/widgets/weather_excel_download_web.dart' as excelDownloader;

import '../../../repository/repository.dart';
import '../../../services/http_service.dart';

// ============================================================
// COLORS
// ============================================================

const Color _kHeader = Color(0xFF15334D);
const Color _kNavy = Color(0xFF15334D);
const Color _kLine = Color(0xFF2374C6);
const Color _kChip = Color(0xFFE2EDF8);
const Color _kInk = Color(0xFF10243E);
const Color _kMuted = Color(0xFF405673);
const Color _kBg = Color(0xFFF5F8FB);
const Color _kBorder = Color(0xFFE0E8F0);
const Color _kGreen = Color(0xFF16A34A);
const Color _kRed = Color(0xFFDC2626);
const Color _kGrey = Color(0xFF64748B);

enum ReportType { today, weekly, monthly }

class SensorDailyReport {
  final String date;
  final double minValue;
  final double maxValue;
  final double averageValue;
  final int validHours;

  const SensorDailyReport({
    required this.date,
    required this.minValue,
    required this.maxValue,
    required this.averageValue,
    required this.validHours,
  });
}

class SensorHourlyReportPage extends StatefulWidget {
  final String deviceSrNo;
  final String sensorSrNo;
  final String sensorName;
  final String userId;
  final String unit;
  final String controllerId;

  const SensorHourlyReportPage({
    super.key,
    required this.deviceSrNo,
    required this.sensorSrNo,
    required this.sensorName,
    required this.userId,
    required this.controllerId,
    required this.unit,
  });

  @override
  State<SensorHourlyReportPage> createState() => _SensorHourlyReportPageState();
}

class _SensorHourlyReportPageState extends State<SensorHourlyReportPage> {
  final Repository repository = Repository(HttpService());

  ReportType selectedReportType = ReportType.today;
  DateTime selectedDate = DateTime.now();

  bool isLoading = false;
  bool isDownloading = false;
  bool showGraph = true;
  bool showTable = true;

  List<SensorHourReportGsm> hourlyReport = [];
  List<SensorDailyReport> dailyReport = [];

  @override
  void initState() {
    super.initState();
    fetchReport();
  }

  // ============================================================
  // FETCH
  // ============================================================

  Future<void> fetchReport() async {
    setState(() {
      isLoading = true;
      hourlyReport = [];
      dailyReport = [];
    });

    try {
      final DateTime end = _rangeEnd();

      // Today -> 1 day, Weekly -> last 7 days, Monthly -> last 30 days
      final int daysBack = selectedReportType == ReportType.today
          ? 0
          : selectedReportType == ReportType.weekly
          ? 6
          : 29;

      final WeatherReportModel model =
      await _fetchModel(end.subtract(Duration(days: daysBack)), end);

      if (!mounted) return;

      setState(() {
        if (selectedReportType == ReportType.today) {
          hourlyReport = _buildHourlyList(model);
        } else {
          dailyReport = calculateDailyReport(model);
        }
      });
    } catch (e, stackTrace) {
      debugPrint('Report error: $e\n$stackTrace');
      if (mounted) _showError('Unable to load report');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<WeatherReportModel> _fetchModel(DateTime from, DateTime to) async {
    final response = await repository.getweatherReport({
      'userId': widget.userId,
      'controllerId': widget.controllerId,
      'fromDate': DateFormat('yyyy-MM-dd').format(from),
      'toDate': DateFormat('yyyy-MM-dd').format(to),
    });
    debugPrint('API Status Code: ${response.statusCode}');
    debugPrint('API Response Body: ${response.body}');
    return weatherReportModelFromJson(response.body);
  }

  // Never go beyond today.
  DateTime _rangeEnd() {
    final DateTime end = _dateOnly(selectedDate);
    final DateTime today = _dateOnly(DateTime.now());
    return end.isAfter(today) ? today : end;
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  // ============================================================
  // DATA HELPERS
  // ============================================================

  List<SensorHourReportGsm> _buildHourlyList(
      WeatherReportModel model, {
        bool skipEmpty = false,
      }) {
    final List<SensorHourReportGsm> list = [];

    for (final datum in model.data) {
      for (final entry in _getHours(datum).entries) {
        if (!_canUseHour(date: datum.date, hour: entry.key)) continue;
        if (skipEmpty && entry.value.trim().isEmpty) continue;

        final parsed = parseSensorHourData(
          raw: entry.value,
          hour: entry.key,
          deviceSrNo: widget.deviceSrNo,
          targetSensor: widget.sensorSrNo,
        );

        if (parsed != null) list.add(parsed);
      }
    }

    list.sort((a, b) => _hourOf(a.hour).compareTo(_hourOf(b.hour)));
    return list;
  }

  int _hourOf(String hour) => int.tryParse(hour.split(':').first) ?? 0;

  List<SensorDailyReport> calculateDailyReport(WeatherReportModel model) {
    final List<SensorDailyReport> result = [];

    for (final datum in model.data) {
      final List<double> values = [];

      for (final entry in _getHours(datum).entries) {
        if (!_canUseHour(date: datum.date, hour: entry.key)) continue;
        if (entry.value.trim().isEmpty) continue;

        final parsed = parseSensorHourData(
          raw: entry.value,
          hour: entry.key,
          deviceSrNo: widget.deviceSrNo,
          targetSensor: widget.sensorSrNo,
        );
        if (parsed == null) continue;

        final double? v = double.tryParse(parsed.value);
        if (v != null) values.add(v);
      }

      if (values.isEmpty) {
        result.add(SensorDailyReport(
          date: datum.date,
          minValue: 0,
          maxValue: 0,
          averageValue: 0,
          validHours: 0,
        ));
        continue;
      }

      final double total = values.fold<double>(0, (a, b) => a + b);

      result.add(SensorDailyReport(
        date: datum.date,
        minValue: values.reduce((a, b) => a < b ? a : b),
        maxValue: values.reduce((a, b) => a > b ? a : b),
        averageValue: total / values.length,
        validHours: values.length,
      ));
    }

    result.sort((a, b) => a.date.compareTo(b.date));
    return result;
  }

  Map<String, String> _getHours(Datum datum) {
    return {
      "00:00": datum.the0000,
      "01:00": datum.the0100,
      "02:00": datum.the0200,
      "03:00": datum.the0300,
      "04:00": datum.the0400,
      "05:00": datum.the0500,
      "06:00": datum.the0600,
      "07:00": datum.the0700,
      "08:00": datum.the0800,
      "09:00": datum.the0900,
      "10:00": datum.the1000,
      "11:00": datum.the1100,
      "12:00": datum.the1200,
      "13:00": datum.the1300,
      "14:00": datum.the1400,
      "15:00": datum.the1500,
      "16:00": datum.the1600,
      "17:00": datum.the1700,
      "18:00": datum.the1800,
      "19:00": datum.the1900,
      "20:00": datum.the2000,
      "21:00": datum.the2100,
      "22:00": datum.the2200,
      "23:00": datum.the2300,
    };
  }

  // Past dates -> all hours. Today -> only hours up to now. Future -> none.
  bool _canUseHour({required String date, required String hour}) {
    final DateTime now = DateTime.now();
    DateTime reportDate;

    try {
      reportDate = DateFormat('yyyy-MM-dd').parse(date);
    } catch (_) {
      return true;
    }

    final DateTime today = _dateOnly(now);
    final DateTime day = _dateOnly(reportDate);

    if (day.isBefore(today)) return true;
    if (day.isAfter(today)) return false;

    return _hourOf(hour) <= now.hour;
  }

  // ============================================================
  // ACTIONS
  // ============================================================

  Future<void> changeReportType(ReportType type) async {
    if (selectedReportType == type) return;
    setState(() => selectedReportType = type);
    await fetchReport();
  }

  Future<void> selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: _kNavy,
              onPrimary: Colors.white,
              onSurface: _kInk,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return;
    setState(() => selectedDate = picked);
    await fetchReport();
  }

  String _getHeaderDate() {
    if (selectedReportType == ReportType.today) {
      return DateFormat('dd MMM yyyy').format(selectedDate);
    }

    final DateTime end = _rangeEnd();
    final int days = selectedReportType == ReportType.weekly ? 6 : 29;
    final DateTime start = end.subtract(Duration(days: days));

    return '${DateFormat('dd MMM').format(start)} - '
        '${DateFormat('dd MMM yyyy').format(end)}';
  }

  String _formatDate(String value) {
    try {
      return DateFormat('dd MMM yyyy').format(DateFormat('yyyy-MM-dd').parse(value));
    } catch (_) {
      return value;
    }
  }

  String _shortDate(String value) {
    try {
      return DateFormat('dd MMM').format(DateFormat('yyyy-MM-dd').parse(value));
    } catch (_) {
      return value;
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  // ============================================================
  // EXCEL EXPORT
  // ============================================================

  CellValue _excelCell(String value) {
    final number = double.tryParse(value.trim());
    return number == null || !number.isFinite
        ? TextCellValue(value)
        : DoubleCellValue(number);
  }

  void _writeDailyExcelSheet(Sheet sheet, WeatherReportModel model) {
    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Average (${widget.unit})'),
      TextCellValue('Min (${widget.unit})'),
      TextCellValue('Max (${widget.unit})'),
    ]);
    for (final day in calculateDailyReport(model)) {
      final valid = day.validHours > 0;
      sheet.appendRow([
        TextCellValue(day.date),
        valid ? DoubleCellValue(day.averageValue) : TextCellValue('NA'),
        valid ? DoubleCellValue(day.minValue) : TextCellValue('NA'),
        valid ? DoubleCellValue(day.maxValue) : TextCellValue('NA'),
      ]);
    }
  }

  Future<void> downloadWeatherExcel() async {
    if (isDownloading) return;
    setState(() => isDownloading = true);

    try {
      final now = DateTime.now();
      final end = _rangeEnd();

      // Export all three periods regardless of the selected tab.
      final models = await Future.wait([
        _fetchModel(end, end),
        _fetchModel(end.subtract(const Duration(days: 6)), end),
        _fetchModel(end.subtract(const Duration(days: 29)), end),
      ]);

      final workbook = Excel.createExcel();
      final todaySheet = workbook['Today'];
      todaySheet.appendRow([
        TextCellValue('Hour'),
        TextCellValue('Value (${widget.unit})'),
        TextCellValue('Min (${widget.unit})'),
        TextCellValue('Max (${widget.unit})'),
        TextCellValue('Avg (${widget.unit})'),
        TextCellValue('Status'),
      ]);

      for (final item in _buildHourlyList(models[0], skipEmpty: true)) {
        final status = item.errorCode == '255'
            ? 'Normal'
            : item.errorCode.trim().isEmpty || item.errorCode == 'NA'
            ? 'NA'
            : 'ERR-${item.errorCode}';

        todaySheet.appendRow([
          TextCellValue(item.hour),
          _excelCell(item.value),
          _excelCell(item.minValue),
          _excelCell(item.maxValue),
          _excelCell(item.averageValue),
          TextCellValue(status),
        ]);
      }

      _writeDailyExcelSheet(workbook['Weekly'], models[1]);
      _writeDailyExcelSheet(workbook['Monthly'], models[2]);
      if (workbook.sheets.containsKey('Sheet1')) workbook.delete('Sheet1');

      final encoded = workbook.encode();
      if (encoded == null) throw StateError('Excel encoding failed');

      final device = widget.deviceSrNo.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final timestamp = DateFormat('yyyy-MM-dd_HH:mm:ss').format(now);
      final fileName = 'Weather_Report_${device}_$timestamp.xlsx';

      final saveResult = await excelDownloader.saveWeatherExcel(
        Uint8List.fromList(encoded),
        fileName,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        backgroundColor: _kGreen,
        content: Text(
            '${saveResult.message}\nFile: ${saveResult.fileName}\nLocation: ${saveResult.location}'),
      ));
    } catch (error, stack) {
      debugPrint('Excel export error: $error\n$stack');
      if (mounted) _showError('Excel download failed: $error');
    } finally {
      if (mounted) setState(() => isDownloading = false);
    }
  }

  // ============================================================
  // STATS
  // ============================================================

  // returns [average, min, max, validCount, totalCount]
  List<num?> _stats() {
    if (selectedReportType == ReportType.today) {
      final values = <double>[];
      final mins = <double>[];
      final maxs = <double>[];

      for (final item in hourlyReport) {
        final double? v = double.tryParse(item.value);
        if (v == null) continue;
        values.add(v);
        mins.add(double.tryParse(item.minValue) ?? v);
        maxs.add(double.tryParse(item.maxValue) ?? v);
      }

      final int total =
      DateUtils.isSameDay(selectedDate, DateTime.now()) ? DateTime.now().hour + 1 : 24;

      if (values.isEmpty) return [null, null, null, 0, total];

      return [
        values.fold<double>(0, (a, b) => a + b) / values.length,
        mins.reduce((a, b) => a < b ? a : b),
        maxs.reduce((a, b) => a > b ? a : b),
        values.length,
        total,
      ];
    }

    final valid = dailyReport.where((d) => d.validHours > 0).toList();
    final int total = selectedReportType == ReportType.weekly ? 7 : 30;

    if (valid.isEmpty) return [null, null, null, 0, total];

    return [
      valid.fold<double>(0, (a, b) => a + b.averageValue) / valid.length,
      valid.map((d) => d.minValue).reduce((a, b) => a < b ? a : b),
      valid.map((d) => d.maxValue).reduce((a, b) => a > b ? a : b),
      valid.length,
      total,
    ];
  }

  String _fmt(num? v) => v == null ? '--' : '${v.toStringAsFixed(2)} ${widget.unit}';

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    // Wide screen (web / tablet) -> side by side layout.
    final bool wide = MediaQuery.of(context).size.width >= 800;

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kHeader,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 56,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.sensorName} Report',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Text(
              _getHeaderDate(),
              style: const TextStyle(fontSize: 11, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Download Excel',
            iconSize: 20,
            onPressed: isDownloading ? null : downloadWeatherExcel,
            icon: isDownloading
                ? const SizedBox(
              height: 16,
              width: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
                : const Icon(Icons.file_download_outlined),
          ),
          IconButton(
            tooltip: 'Table',
            iconSize: 20,
            color: showTable ? Colors.white : Colors.white54,
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: () => setState(() => showTable = !showTable),
          ),
          IconButton(
            tooltip: 'Graph',
            iconSize: 20,
            color: showGraph ? Colors.white : Colors.white54,
            icon: const Icon(Icons.show_chart),
            onPressed: () => setState(() => showGraph = !showGraph),
          ),
          IconButton(
            tooltip: 'Select Date',
            iconSize: 20,
            icon: const Icon(Icons.calendar_today_outlined),
            onPressed: selectDate,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _topRow(wide),
          const SizedBox(height: 10),
          if (isLoading)
            const SizedBox(
              height: 300,
              child: Center(child: CircularProgressIndicator(color: _kNavy)),
            )
          else ...[
            _statCards(),
            const SizedBox(height: 10),
            if (showGraph) ...[
              // Graph (left) + Summary box (right)
              wide
                  ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _chartCard()),
                    const SizedBox(width: 10),
                    SizedBox(width: 260, child: _summaryCard(fill: true)),
                  ],
                ),
              )
                  : Column(
                children: [
                  _chartCard(),
                  const SizedBox(height: 10),
                  _summaryCard(),
                ],
              ),
              const SizedBox(height: 10),
            ],
            if (showTable)
              selectedReportType == ReportType.today
                  ? _hourlyTable()
                  : _dailyTable(),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // TOP WIDGETS
  // ============================================================

  // Row 1: Today / Weekly / Monthly  +  gap  +  date card
  Widget _topRow(bool wide) {
    final Widget tabs = Row(
      children: [
        _tab('Today', Icons.calendar_today_outlined, ReportType.today),
        const SizedBox(width: 6),
        _tab('Weekly', Icons.bar_chart, ReportType.weekly),
        const SizedBox(width: 6),
        _tab('Monthly', Icons.calendar_month_outlined, ReportType.monthly),
      ],
    );

    if (wide) {
      return Row(
        children: [
          // tabs ~55% | gap ~19% | date card ~26%
          Expanded(flex: 55, child: tabs),
          const Spacer(flex: 19),
          Expanded(flex: 26, child: _dateCard()),
        ],
      );
    }

    return Column(
      children: [
        tabs,
        const SizedBox(height: 8),
        _dateCard(),
      ],
    );
  }

  Widget _iconCircle(IconData icon, double size) {
    return Container(
      height: size,
      width: size,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: _kChip),
      child: Icon(icon, size: size * 0.55, color: _kNavy),
    );
  }

  Widget _tab(String title, IconData icon, ReportType type) {
    final bool selected = selectedReportType == type;

    return Expanded(
      child: ElevatedButton(
        onPressed: () => changeReportType(type),
        style: ElevatedButton.styleFrom(
          backgroundColor: selected ? _kNavy : Colors.white,
          foregroundColor: selected ? Colors.white : _kInk,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: selected ? _kNavy : _kBorder),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14),
            const SizedBox(width: 4),
            Text(
              title,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateCard() {
    return InkWell(
      onTap: selectDate,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: _boxDecoration(),
        child: Row(
          children: [
            const Icon(Icons.calendar_month, size: 16, color: _kNavy),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _getHeaderDate(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _kInk,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 20, color: _kMuted),
          ],
        ),
      ),
    );
  }

  BoxDecoration _boxDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: painting.Border.all(color: _kBorder),
    );
  }

  // ============================================================
  // STAT CARDS (Average / Min / Max)
  // ============================================================

  Widget _statCards() {
    final s = _stats();

    return Row(
      children: [
        _statCard('Average', _fmt(s[0]), Icons.thermostat),
        const SizedBox(width: 8),
        _statCard('Minimum', _fmt(s[1]), Icons.arrow_downward),
        const SizedBox(width: 8),
        _statCard('Maximum', _fmt(s[2]), Icons.arrow_upward),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: _boxDecoration(),
        child: Row(
          children: [
            _iconCircle(icon, 30),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 10, color: _kMuted)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _kInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // CHART
  // ============================================================

  Widget _chartCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _boxDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _iconCircle(Icons.thermostat, 28),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.sensorName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _kInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selectedReportType == ReportType.today
                          ? DateFormat('dd MMM yyyy').format(selectedDate)
                          : selectedReportType == ReportType.weekly
                          ? 'Weekly Average Trend'
                          : 'Monthly Average Trend',
                      style: const TextStyle(fontSize: 11, color: _kMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _kChip,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  widget.unit,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _kNavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(height: 230, child: _buildChart()),
        ],
      ),
    );
  }

  Widget _buildChart() {
    final bool isToday = selectedReportType == ReportType.today;
    final bool weekly = selectedReportType == ReportType.weekly;

    final List<FlSpot> spots = [];
    final Map<int, String> tips = {}; // x -> tooltip text

    if (isToday) {
      for (final item in hourlyReport) {
        final double? v = double.tryParse(item.value);
        if (v == null) continue;

        final int hour = _hourOf(item.hour);
        final String? ts = item.timeStamp;

        spots.add(FlSpot(hour.toDouble(), v));
        tips.putIfAbsent(hour, () => (ts != null && ts.isNotEmpty) ? ts : '${item.hour}:00');
      }
    } else {
      for (int i = 0; i < dailyReport.length; i++) {
        final d = dailyReport[i];
        if (d.validHours == 0) continue;

        spots.add(FlSpot(i.toDouble(), d.averageValue));
        tips[i] = _formatDate(d.date);
      }
    }

    if (spots.isEmpty) {
      return const Center(
        child: Text(
          'No graph data available',
          style: TextStyle(fontSize: 12, color: _kMuted),
        ),
      );
    }

    // X range
    double maxX;
    if (isToday) {
      maxX = DateUtils.isSameDay(selectedDate, DateTime.now())
          ? DateTime.now().hour.toDouble()
          : 23;
    } else {
      maxX = (dailyReport.length - 1).toDouble();
    }
    if (maxX < 1) maxX = 1;

    // Y range
    final double minV = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    final double maxV = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);

    double range = maxV - minV;
    if (range == 0) range = maxV.abs() * 0.2;
    if (range == 0) range = 10;

    double minY = minV - range * 0.2;
    if (minV >= 0 && minY < 0) minY = 0;
    final double maxY = maxV + range * 0.2;

    // X axis label
    String xLabel(int x) {
      if (isToday) {
        if (x < 0 || x > maxX) return '';
        if (x % 3 != 0 && x != maxX.toInt()) return '';
        return '${x.toString().padLeft(2, '0')}:00';
      }
      if (x < 0 || x >= dailyReport.length) return '';
      if (!weekly && x % 5 != 0 && x != dailyReport.length - 1) return '';
      return _shortDate(dailyReport[x].date);
    }

    const TextStyle axisStyle = TextStyle(fontSize: 9, color: _kMuted);

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
          const FlLine(color: Color(0xFFE4EAF0), strokeWidth: 1),
        ),
        borderData: FlBorderData(
          show: true,
          border: const painting.Border(
            left: BorderSide(color: _kBorder),
            bottom: BorderSide(color: _kBorder),
          ),
        ),
        titlesData: FlTitlesData(
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            axisNameWidget: Text(widget.unit, style: axisStyle),
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 50,
              getTitlesWidget: (value, meta) =>
                  Text(value.toStringAsFixed(1), style: axisStyle),
            ),
          ),
          bottomTitles: AxisTitles(
            axisNameWidget: Text(isToday ? 'Hour' : 'Date', style: axisStyle),
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: isToday ? 35 : 45,
              interval: 1,
              getTitlesWidget: (value, meta) {
                if (value != value.toInt()) return const SizedBox.shrink();
                final String label = xLabel(value.toInt());
                if (label.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(label, style: axisStyle),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => _kHeader,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final String head = tips[spot.x.round()] ?? '';
                final String value = '${spot.y.toStringAsFixed(2)} ${widget.unit}';

                return LineTooltipItem(
                  isToday ? '$head\n$value' : '$head\nAvg: $value\n',
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                );
              }).toList();
            },
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            barWidth: 2,
            color: _kLine,
            dotData: FlDotData(
              getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                radius: 3,
                color: _kLine,
                strokeWidth: 1,
                strokeColor: Colors.white,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: _kLine.withValues(alpha: 0.15),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SUMMARY
  // ============================================================

  // fill = true -> box takes the same height as the graph box (side by side).
  Widget _summaryCard({bool fill = false}) {
    final s = _stats();
    final bool isToday = selectedReportType == ReportType.today;

    final String title = isToday
        ? 'Daily Summary'
        : selectedReportType == ReportType.weekly
        ? 'Weekly Summary'
        : 'Monthly Summary';

    final List<Widget> rows = [
      _summaryRow(Icons.calendar_month_outlined, 'Period', _getHeaderDate()),
      _summaryRow(Icons.schedule, 'Average', _fmt(s[0])),
      _summaryRow(Icons.arrow_downward, 'Minimum', _fmt(s[1])),
      _summaryRow(Icons.arrow_upward, 'Maximum', _fmt(s[2])),
      _summaryRow(
        Icons.monitor_heart_outlined,
        isToday ? 'Valid Hours' : 'Valid Days',
        '${s[3]} / ${s[4]}',
        last: true,
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _boxDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              _iconCircle(Icons.bar_chart, 28),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _kInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (fill)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: rows,
              ),
            )
          else
            ...rows,
        ],
      ),
    );
  }

  Widget _summaryRow(IconData icon, String label, String value, {bool last = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: last
            ? null
            : const painting.Border(bottom: BorderSide(color: _kBorder)),
      ),
      child: Row(
        children: [
          _iconCircle(icon, 22),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontSize: 11, color: _kMuted)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _kInk,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // TABLES
  // ============================================================

  Widget _tableCard(List<MapEntry<IconData, String>> headers, List<DataRow> rows) {
    return Container(
      width: double.infinity,
      decoration: _boxDecoration(),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: MediaQuery.of(context).size.width - 24,
          ),
          child: DataTable(
            columnSpacing: 24,
            headingRowHeight: 36,
            dataRowMinHeight: 32,
            dataRowMaxHeight: 32,
            headingRowColor: WidgetStateProperty.all(_kNavy),
            headingTextStyle: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
            dataTextStyle: const TextStyle(color: _kInk, fontSize: 11),
            columns: headers.map((h) {
              return DataColumn(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(h.key, size: 13, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(h.value),
                  ],
                ),
              );
            }).toList(),
            rows: rows,
          ),
        ),
      ),
    );
  }

  Widget _emptyBox(String text) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _boxDecoration(),
      child: Center(
        child: Text(text, style: const TextStyle(fontSize: 12, color: _kMuted)),
      ),
    );
  }

  String _withUnit(String v) => v == 'NA' ? 'NA' : '$v ${widget.unit}';

  Widget _hourlyTable() {
    if (hourlyReport.isEmpty) return _emptyBox('No hourly data available');

    return _tableCard(
      [
        MapEntry(Icons.schedule, 'Hour'),
        MapEntry(Icons.show_chart, 'Value'),
        MapEntry(Icons.arrow_downward, 'Min'),
        MapEntry(Icons.arrow_upward, 'Max'),
        MapEntry(Icons.functions, 'Avg'),
        MapEntry(Icons.verified_outlined, 'Status'),
      ],
      hourlyReport.map((item) {
        return DataRow(cells: [
          DataCell(Text(item.hour, style: const TextStyle(fontWeight: FontWeight.w600))),
          DataCell(Text(_withUnit(item.value))),
          DataCell(Text(_withUnit(item.minValue))),
          DataCell(Text(_withUnit(item.maxValue))),
          DataCell(Text(_withUnit(item.averageValue))),
          DataCell(_statusText(item.errorCode)),
        ]);
      }).toList(),
    );
  }

  Widget _dailyTable() {
    if (dailyReport.isEmpty) return _emptyBox('No report data available');

    String cell(SensorDailyReport d, double v) =>
        d.validHours == 0 ? 'NA' : '${v.toStringAsFixed(2)} ${widget.unit}';

    return _tableCard(
      [
        MapEntry(Icons.calendar_month_outlined, 'Date'),
        MapEntry(Icons.show_chart, 'Average'),
        MapEntry(Icons.arrow_downward, 'Minimum'),
        MapEntry(Icons.arrow_upward, 'Maximum'),
      ],
      dailyReport.map((d) {
        return DataRow(cells: [
          DataCell(Text(_formatDate(d.date), style: const TextStyle(fontWeight: FontWeight.w600))),
          DataCell(Text(cell(d, d.averageValue))),
          DataCell(Text(cell(d, d.minValue))),
          DataCell(Text(cell(d, d.maxValue))),
        ]);
      }).toList(),
    );
  }

  Widget _statusText(String code) {
    Color color;
    String text;

    if (code == '255') {
      color = _kGreen;
      text = 'Normal';
    } else if (code == 'NA' || code.trim().isEmpty) {
      color = _kGrey;
      text = 'NA';
    } else {
      color = _kRed;
      text = 'ERR-$code';
    }

    return Text(
      text,
      style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 11),
    );
  }
}
