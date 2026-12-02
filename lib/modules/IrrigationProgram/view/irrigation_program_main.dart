import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hex/modules/IrrigationProgram/view/preview_screen.dart';
import 'package:hex/modules/IrrigationProgram/view/schedule_screen.dart';
import 'package:hex/modules/IrrigationProgram/view/selection_screen.dart';
import 'package:hex/modules/IrrigationProgram/view/sequence_screen.dart';
import 'package:hex/modules/IrrigationProgram/view/water_and_fertilizer_screen.dart';
import 'package:hex/utils/Theme/oro_theme.dart';
import 'package:provider/provider.dart';
import '../../../models/customer/site_model.dart';
import '../../../utils/constants.dart';
import '../state_management/irrigation_program_provider.dart';
import '../../../StateManagement/mqtt_payload_provider.dart';
import '../widgets/custom_alert_dialog.dart';
import 'dart:convert';
import '../../../services/http_service.dart';
import '../../../services/mqtt_service.dart';
import '../../../utils/environment.dart';
import '../../../utils/helpers/log_print.dart';
import '../../../utils/network_utils.dart';
import '../../SystemDefinitions/widgets/custom_snack_bar.dart';
import '../repository/irrigation_program_repo.dart';
import '../widgets/progress_dialog_ecogem.dart';
import '../widgets/irrigation_program_mobile_wrapper.dart';
import 'alarm_screen.dart';
import 'conditions_screen.dart';
import 'done_screen.dart';
import 'program_library.dart';

class IrrigationProgram extends StatefulWidget {
  final int userId;
  final int customerId;
  final int groupId;
  final int categoryId;
  final int controllerId;
  final String deviceId;
  final int serialNumber;
  final String? programType;
  final bool fromDealer;
  final bool toDashboard;
  final int modelId;
  final String deviceName;
  final String categoryName;
  final List<NodeListModel> nodeList;

  const IrrigationProgram({
    Key? irrigationProgramKey,
    required this.userId,
    required this.controllerId,
    required this.serialNumber,
    this.programType,
    required this.deviceId,
    required this.fromDealer,
    required this.groupId,
    required this.categoryId,
    this.toDashboard = false,
    required this.customerId,
    required this.modelId,
    required this.deviceName,
    required this.categoryName,
    required this.nodeList,
  }) : super(key: irrigationProgramKey);

  @override
  State<IrrigationProgram> createState() => _IrrigationProgramState();
}

class _IrrigationProgramState extends State<IrrigationProgram> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late List<String> labels;
  late List<IconData> icons;
  late MqttPayloadProvider mqttPayloadProvider;
  bool _isDialogShowing = false;
  bool _isSavingProgram = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final irrigationProvider = Provider.of<IrrigationProgramMainProvider>(context, listen: false);
    
    mqttPayloadProvider = Provider.of<MqttPayloadProvider>(context, listen: false);

    final result = irrigationProvider.getLabelAndIcon(
      sno: widget.serialNumber,
      programType: widget.programType,
      conditionLibrary: irrigationProvider.conditionsLibraryIsNotEmpty,
    );
    labels = result.labels;
    icons = result.icons;

    _tabController = TabController(length: labels.length, vsync: this);
    _tabController.addListener(() {
      irrigationProvider.updateTabIndex(_tabController.index);
    });

    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchData();
      });
    }
  }

  void _showLoadingDialog() {
    if (_isDialogShowing) return;
    _isDialogShowing = true;
    showAdaptiveDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text("Loading program data...", style: TextStyle(fontWeight: FontWeight.w500)),
              SizedBox(height: 8),
              Text("Please wait while we sync your settings", style: TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
  }

  void _hideLoadingDialog() {
    if (_isDialogShowing) {
      Navigator.of(context, rootNavigator: true).pop();
      _isDialogShowing = false;
    }
  }

  Future<void> _fetchData() async {
    setState(() {
      _errorMessage = null;
    });

    _showLoadingDialog();

    try {
      final irrigationProvider = Provider.of<IrrigationProgramMainProvider>(context, listen: false);
      irrigationProvider.updateTabIndex(0);

      // Fetch sequence data first as other data might depend on it
      await irrigationProvider.getUserProgramSequence(
        userId: widget.customerId,
        controllerId: widget.controllerId,
        serialNumber: widget.serialNumber,
        groupId: widget.groupId,
        categoryId: widget.categoryId,
        modelId: widget.modelId,
      );

      // Fetch other data in parallel
      await Future.wait([
        irrigationProvider.doneData(widget.customerId, widget.controllerId, widget.serialNumber),
        irrigationProvider.scheduleData(widget.customerId, widget.controllerId, widget.serialNumber),
        irrigationProvider.getUserProgramCondition(widget.customerId, widget.controllerId, widget.serialNumber),
        irrigationProvider.getWaterAndFertData(
          userId: widget.customerId,
          controllerId: widget.controllerId,
          serialNumber: widget.serialNumber,
        ),
        irrigationProvider.getUserProgramSelection(widget.customerId, widget.controllerId, widget.serialNumber),
        irrigationProvider.getUserProgramAlarm(widget.customerId, widget.controllerId, widget.serialNumber),
      ]);

      if (mounted) {
        final result = irrigationProvider.getLabelAndIcon(
          sno: widget.serialNumber,
          programType: widget.programType,
          conditionLibrary: irrigationProvider.conditionsLibraryIsNotEmpty,
        );
        setState(() {
          labels = result.labels;
          icons = result.icons;
          if (_tabController.length != labels.length) {
            final oldIndex = _tabController.index;
            _tabController.dispose();
            _tabController = TabController(
              length: labels.length,
              vsync: this,
              initialIndex: oldIndex < labels.length ? oldIndex : 0,
            );
            _tabController.addListener(() {
              irrigationProvider.updateTabIndex(_tabController.index);
            });
          }
        });
        _hideLoadingDialog();
      }
    } catch (e, stackTrace) {
      debugPrint("Error fetching irrigation program data: $e");
      debugPrint(stackTrace.toString());
      if (mounted) {
        _hideLoadingDialog();
        setState(() {
          _errorMessage = "Failed to load irrigation program data: $e";
        });
        _showErrorDialog();
      }
    }
  }

  void _showErrorDialog() {
    showAdaptiveDialog(
      context: context,
      builder: (context) => CustomAlertDialog(
        title: "Error",
        content: "Some data failed to load. Would you like to try again or go back?",
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _fetchData();
            },
            child: const Text("Try Again"),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            },
            child: const Text("Go Back", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _navigateToTab(int tabIndex) {
    if (_tabController.index != tabIndex) {
      _tabController.animateTo(tabIndex);
    }
  }

  void _navigateToNextTab() {
    _tabController.animateTo((_tabController.index + 1) % _tabController.length);
  }

  void _navigateToPreviousTab() {
    _tabController.animateTo((_tabController.index - 1 + _tabController.length) % _tabController.length);
  }

  bool _validateBeforeGoingTo(int targetIndex, IrrigationProgramMainProvider mainProvider) {
    if (widget.programType != "Irrigation Program") {
      return true;
    }

    final threshold = labels.length == 7 ? 2 : 3;
    if (targetIndex <= threshold) {
      return true;
    }

    if (!mainProvider.selectedObjects!.any((element) => element.objectId == 2)) {
      _showValidationAlert(content: "Please select at least one head unit!");
      return false;
    }

    if (!mainProvider.isPumpStationMode && mainProvider.pump!.isNotEmpty && !mainProvider.selectedObjects!.any((element) => element.objectId == 5) && !AppConstants.ecoGemFlowControlValveModel.contains(widget.modelId)) {
      if (!mainProvider.ignoreValidation) {
        _showValidationAlert(
          content: "Are you sure to proceed without pump selection?",
          showConfirm: true,
          onConfirm: () {
            mainProvider.ignoreValidation = true;
            _navigateToTab(targetIndex);
          },
          targetIndex: targetIndex,
        );
        return false;
      }
      return true;
    }

    if (mainProvider.isPumpStationMode) {
      final result = mainProvider.calculateTotalFlowRate();
      if (result['sequenceData'].isNotEmpty) {
        _showFlowRateWarning(result);
        return false;
      }
    }

    return true;
  }

  void _showValidationAlert({
    required String content,
    bool showConfirm = false,
    VoidCallback? onConfirm,
    int? targetIndex,
  }) {
    showAdaptiveDialog(
      context: context,
      builder: (context) => CustomAlertDialog(
        title: "Warning",
        content: content,
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              if (showConfirm && onConfirm != null && targetIndex != null) {
                onConfirm();
              }
            },
            child: Text(showConfirm ? "Yes" : "OK"),
          ),
          if (showConfirm)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("No", style: TextStyle(color: Colors.red)),
            ),
        ],
      ),
    );
  }

  void _showFlowRateWarning(Map<String, dynamic> validationData) {
    final mainProvider = Provider.of<IrrigationProgramMainProvider>(context, listen: false);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.red),
            Text("Warning!", style: TextStyle(color: Colors.red)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Pump station range is not sufficient for zone's valve flow rate!",
              style: TextStyle(fontWeight: FontWeight.w300, fontStyle: FontStyle.italic),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Pump station range', style: TextStyle(color: Colors.black)),
                const SizedBox(width: 20),
                Text(
                  '${validationData['pumpFlowRate']} L/hr',
                  style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for(var seq in validationData['sequenceData'])
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${seq['name']}', style: const TextStyle(color: Colors.black)),
                  const SizedBox(width: 20),
                  Text(
                    '${seq['flowrate']} L/hr',
                    style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  void _handleTabNavigation(int targetIndex) {
    final mainProvider = Provider.of<IrrigationProgramMainProvider>(context, listen: false);
    if (_tabController.index == 0 && mainProvider.irrigationLine!.sequence.any((element) => element['valve'].isEmpty)) {
      _showSequenceWarning(mainProvider);
    } else if (_validateBeforeGoingTo(targetIndex, mainProvider)) {
      _navigateToTab(targetIndex);
    }
  }

  void _showSequenceWarning(IrrigationProgramMainProvider mainProvider) {
    final indexWhereEmpty = mainProvider.irrigationLine!.sequence.indexWhere((element) => element['valve'].isEmpty);
    showAdaptiveDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Warning!'),
        content: RichText(
          text: TextSpan(
            children: [
              const TextSpan(text: 'There is no valve configured at ', style: TextStyle(color: Colors.black)),
              TextSpan(
                text: '${mainProvider.irrigationLine!.sequence[indexWhereEmpty]['name']}',
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  Future<void> _saveAndSendProgram(BuildContext context, {required bool isSend}) async {
    if (_isSavingProgram) {
      AppLog.log("[PROGRAM] Save/Send click ignored: Operation already in progress.");
      return;
    }

    AppLog.log("[PROGRAM] ${isSend ? 'Send' : 'Save'} button clicked for serial: ${widget.serialNumber}, controller: ${widget.controllerId}, device: ${widget.deviceId}");

    final mainProvider = Provider.of<IrrigationProgramMainProvider>(context, listen: false);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    // 1. Validation
    if (mainProvider.irrigationLine == null || mainProvider.irrigationLine!.sequence.isEmpty) {
      AppLog.log("[PROGRAM] Validation result: FAILED (Sequence empty)");
      _showValidationAlert(content: "Select valves to be in sequence for Irrigation Program");
      return;
    }

    if (!_validateBeforeGoingTo(labels.length - 1, mainProvider)) {
      AppLog.log("[PROGRAM] Validation result: FAILED (Form validation)");
      return;
    }

    AppLog.log("[PROGRAM] Validation result: PASSED");

    // 2. Check Network Connection
    bool isOnline = await NetworkUtils.checkNow();
    AppLog.log("[PROGRAM] MQTT connection status / Network Online: $isOnline");
    if (!isOnline) {
      _showValidationAlert(content: "Internet connection is unavailable. Please check network and try again.");
      return;
    }

    setState(() {
      _isSavingProgram = true;
    });

    final effectiveSerial = widget.serialNumber == 0 ? mainProvider.serialNumberCreation : widget.serialNumber;

    try {
      Map<String, dynamic> dataToMqtt = mainProvider.dataToMqtt(effectiveSerial, widget.programType);
      Map<String, dynamic> dataToMqttEcoGem = {};
      dynamic ecoGemWFPayload;
      List<String> ecoGemWFPayloadList = [];

      if (AppConstants.ecoGemAndPlusModelList.contains(widget.modelId)) {
        dataToMqttEcoGem = mainProvider.dataToMqttForEcoGem(effectiveSerial, widget.programType);
        ecoGemWFPayload = mainProvider.ecoGemPayloadForWF(effectiveSerial);
        ecoGemWFPayloadList.add(jsonEncode(dataToMqttEcoGem));
        for (int i = 0; i < ecoGemWFPayload.length; i++) {
          final payload = {
            "260${i + 1}": {"2501": ecoGemWFPayload[i]}
          };
          ecoGemWFPayloadList.add(jsonEncode(payload));
        }
      }

      final generatedPayload = AppConstants.ecoGemAndPlusModelList.contains(widget.modelId)
          ? ecoGemWFPayloadList
          : dataToMqtt;
      AppLog.log("[PROGRAM] Generated payload: $generatedPayload");

      Map<String, dynamic> userData = {
        "defaultProgramName": mainProvider.defaultProgramName,
        "userId": widget.customerId,
        "controllerId": widget.controllerId,
        "createUser": widget.userId,
        "serialNumber": effectiveSerial,
        "sequence": mainProvider.irrigationLine!.sequence,
        "schedule": mainProvider.sampleScheduleModel!.toJson(),
        "conditions": mainProvider.sampleConditions != null ? mainProvider.sampleConditions!.toJson() : [],
        "waterAndFert": mainProvider.sequenceData,
        "selection": {
          ...mainProvider.additionalData!.toJson(),
          "selected": mainProvider.selectedObjects!.map((e) => e.toJson()).toList(),
        },
        "alarm": mainProvider.newAlarmList!.toJson(),
        "programName": mainProvider.programName,
        "priority": mainProvider.priority,
        "delayBetweenZones": mainProvider.programDetails!.delayBetweenZones,
        "adjustPercentage": mainProvider.programDetails!.adjustPercentage,
        "cyclicOnTime": "00:00:00",
        "cyclicOffTime": "00:00:00",
        "isPressureEnabled": mainProvider.enablePressure ? '1' : '0',
        "pressure": mainProvider.setPressure,
        "incompleteRestart": mainProvider.isCompletionEnabled ? "1" : "0",
        "controllerReadStatus": '0',
        "programType": mainProvider.selectedProgramType,
        "hardware": generatedPayload,
      };

      AppLog.log("[PROGRAM] Modified program data: ${jsonEncode(userData)}");

      String controllerReadStatus = '0';

      if (isSend) {
        AppLog.log("[PROGRAM] MQTT publish topic: ${Environment.mqttPublishTopic}/${widget.deviceId}");

        try {
          if (AppConstants.ecoGemAndPlusModelList.contains(widget.modelId)) {
            final result = await showDialog<String>(
              context: context,
              barrierDismissible: false,
              builder: (BuildContext dialogContext) {
                return EcoGemProgressDialog(
                  payloads: ecoGemWFPayloadList,
                  deviceId: widget.deviceId,
                  mqttService: MqttService(),
                );
              },
            );

            if (result != null) {
              controllerReadStatus = result;
              AppLog.log("[PROGRAM] Hardware acknowledgement (EcoGem): $result");
            }
          } else {
            await validatePayloadSent(
              dialogContext: context,
              context: context,
              mqttPayloadProvider: mqttPayloadProvider,
              acknowledgedFunction: () {
                controllerReadStatus = "1";
                AppLog.log("[PROGRAM] Hardware acknowledgement: SUCCESS (Code 2500)");
              },
              payload: dataToMqtt,
              payloadCode: "2500",
              deviceId: widget.deviceId,
            );
          }
        } catch (error, stackTrace) {
          AppLog.log("[PROGRAM] Exception during hardware publish: $error\n$stackTrace");
        }
      }

      userData['controllerReadStatus'] = controllerReadStatus;

      AppLog.log("[PROGRAM] API request: createUserProgram...");
      final IrrigationProgramRepository repository = IrrigationProgramRepository(HttpService());
      final createUserProgram = await repository.createUserProgram(userData);
      final response = jsonDecode(createUserProgram.body);
      AppLog.log("[PROGRAM] API response: code ${createUserProgram.statusCode}, body: ${createUserProgram.body}");

      if (createUserProgram.statusCode == 200) {
        await mainProvider.programLibraryData(widget.customerId, widget.controllerId);
        if (mounted) {
          scaffoldMessenger.showSnackBar(CustomSnackBar(
            message: response['message'] ?? (isSend ? "Program saved & sent successfully!" : "Program saved successfully!"),
            color: Colors.green.shade700,
          ));
          navigator.pop();
        }
      } else {
        if (mounted) {
          scaffoldMessenger.showSnackBar(CustomSnackBar(
            message: response['message'] ?? "Failed to save program.",
            color: Colors.red.shade700,
          ));
        }
      }
    } catch (error, stackTrace) {
      AppLog.log("[PROGRAM] Exception and stack trace: $error\n$stackTrace");
      if (mounted) {
        scaffoldMessenger.showSnackBar(CustomSnackBar(
          message: "Failed to save program: $error",
          color: Colors.red.shade700,
        ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSavingProgram = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ));

    final mainProvider = Provider.of<IrrigationProgramMainProvider>(context);
    mqttPayloadProvider = Provider.of<MqttPayloadProvider>(context, listen: true);

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text("Error"),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 60, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _fetchData,
                  icon: const Icon(Icons.refresh),
                  label: const Text("Try Again"),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (mainProvider.irrigationLine != null && mainProvider.programDetails != null) {
      final isIrrigationProgram = (mainProvider.programDetails!.programType == "Irrigation Program") ||
          (mainProvider.selectedProgramType == "Irrigation Program");

      final programName = widget.serialNumber == 0
          ? "New Program"
          : mainProvider.programDetails!.programName.isNotEmpty
          ? (mainProvider.programName == '' ? "Program ${mainProvider.programCount + 1}" : mainProvider.programName)
          : mainProvider.programDetails!.defaultProgramName;

      final sequenceLength = mainProvider.irrigationLine?.sequence.length ?? 0;
      final priority = mainProvider.programDetails?.priority ?? "Low";

      return DefaultTabController(
        length: labels.length,
        child: Scaffold(
          backgroundColor: const Color(0xFFF8FAFC),
          body: Column(
            children: [
              // Responsive Header
              LayoutBuilder(
                builder: (context, headerConstraints) {
                  final isMobileHeader = headerConstraints.maxWidth < 600;

                  return Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobileHeader ? 12 : 20,
                      vertical: isMobileHeader ? 8 : 12,
                    ),
                    color: Colors.white,
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () {
                            mainProvider.programLibraryData(widget.customerId, widget.controllerId);
                            Navigator.pop(context);
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Color(0xFFF1F5F9),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.arrow_back, size: 18, color: Color(0xFF1E293B)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: primaryPurple,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.water_drop, color: Colors.white, size: 18),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                programName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isMobileHeader ? 15 : 18,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                '$sequenceLength Segments · Priority: $priority',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isMobileHeader ? 11 : 12,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton(
                              onPressed: _isSavingProgram ? null : () => _saveAndSendProgram(context, isSend: false),
                              style: OutlinedButton.styleFrom(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                padding: EdgeInsets.symmetric(
                                  horizontal: isMobileHeader ? 10 : 14,
                                  vertical: isMobileHeader ? 6 : 10,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.save_outlined, size: 16),
                                  if (!isMobileHeader) ...[
                                    const SizedBox(width: 4),
                                    const Text("Save"),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              onPressed: _isSavingProgram ? null : () => _saveAndSendProgram(context, isSend: true),
                              style: FilledButton.styleFrom(
                                backgroundColor: primaryPurple,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                padding: EdgeInsets.symmetric(
                                  horizontal: isMobileHeader ? 12 : 16,
                                  vertical: isMobileHeader ? 6 : 10,
                                ),
                              ),
                              child: _isSavingProgram
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.send_rounded, size: 16, color: Colors.white),
                                        const SizedBox(width: 4),
                                        Text(
                                          isMobileHeader ? "Send" : "Save & Send",
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: isMobileHeader ? 12 : 13,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),

              // Horizontal Stepper Bar
              Container(
                color: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(labels.length, (i) {
                      final isSelected = _tabController.index == i;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: InkWell(
                          onTap: () => _handleTabNavigation(i),
                          borderRadius: BorderRadius.circular(20),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? primaryPurple : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: isSelected ? Colors.white.withValues(alpha: 0.25) : const Color(0xFFE2E8F0),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isSelected ? Colors.white : const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  labels[i],
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    color: isSelected ? Colors.white : const Color(0xFF475569),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),

              // Step SubHeader
              _buildStepSubHeader(mainProvider.selectedTabIndex, labels[mainProvider.selectedTabIndex], labels.length),

              // Tab View Content
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (int i = 0; i < labels.length; i++)
                      _buildTabContent(
                        index: i,
                        isIrrigationProgram: isIrrigationProgram,
                        conditionsLibraryIsNotEmpty: (mainProvider.conditionsLibraryIsNotEmpty),
                      ),
                  ],
                ),
              ),

              // Bottom Navigation Bar
              LayoutBuilder(
                builder: (context, navConstraints) {
                  final isMobileNav = navConstraints.maxWidth < 600;

                  return Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isMobileNav ? 12 : 24,
                      vertical: isMobileNav ? 8 : 12,
                    ),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (mainProvider.selectedTabIndex > 0)
                          TextButton.icon(
                            onPressed: _navigateToPreviousTab,
                            icon: const Icon(Icons.arrow_back, size: 16, color: Color(0xFF475569)),
                            label: Text(
                              isMobileNav ? "Prev" : "Previous Step",
                              style: const TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                          )
                        else
                          SizedBox(width: isMobileNav ? 40 : 110),

                        // Pagination Dots
                        Flexible(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(labels.length, (i) {
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  margin: EdgeInsets.symmetric(horizontal: isMobileNav ? 2 : 3),
                                  width: i == mainProvider.selectedTabIndex ? (isMobileNav ? 16 : 20) : (isMobileNav ? 5 : 7),
                                  height: isMobileNav ? 5 : 7,
                                  decoration: BoxDecoration(
                                    color: i == mainProvider.selectedTabIndex ? primaryPurple : const Color(0xFFCBD5E1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),

                        if (mainProvider.selectedTabIndex < labels.length - 1)
                          FilledButton.icon(
                            onPressed: () {
                              final nextIndex = _tabController.index + 1;
                              final mainProvider = Provider.of<IrrigationProgramMainProvider>(context, listen: false);
                              if (_tabController.index == 0 &&
                                  mainProvider.irrigationLine!.sequence.any((element) => element['valve'].isEmpty)) {
                                _showSequenceWarning(mainProvider);
                              } else if (_validateBeforeGoingTo(nextIndex, mainProvider)) {
                                _navigateToNextTab();
                              }
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: primaryPurple,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: EdgeInsets.symmetric(
                                horizontal: isMobileNav ? 12 : 18,
                                vertical: isMobileNav ? 8 : 10,
                              ),
                            ),
                            label: Text(
                              isMobileNav ? "Next" : "Next Step",
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            icon: const Icon(Icons.arrow_forward, size: 16, color: Colors.white),
                          )
                        else
                          SizedBox(width: isMobileNav ? 40 : 110),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    } else {
      final title = widget.serialNumber == 0 ? "New Program" : "Program ${widget.serialNumber}";
      return Scaffold(
        appBar: AppBar(
          title: Text(title),
          centerTitle: true,
          leading: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back, color: Colors.white),
          ),
        ),
        body: Container(
          color: Colors.grey[50],
        ),
      );
    }
  }

  Widget _buildStepSubHeader(int currentIndex, String label, int totalCount) {
    final progress = (((currentIndex + 1) / totalCount) * 100).toInt();
    String getStepDescription(String stepName) {
      switch (stepName) {
        case 'Sequence':
          return 'Configure Segments, plots, and valve distribution';
        case 'Schedule':
          return 'Select execution strategy: No Planning Method, By Days, By Run List, or By Program';
        case 'Conditions':
          return 'Set sensor triggers that allow or stop a run';
        case 'Selection':
          return 'Configure hardware and line selection settings';
        case 'Water & Fert':
          return 'Configure irrigation and fertigation parameters';
        case 'Alarm':
          return 'Set notification triggers and system alerts';
        default:
          return 'Configure program settings and parameters';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      color: primaryBackground,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'STEP ${currentIndex + 1} OF $totalCount · ${label.toUpperCase()}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: primaryPurple,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                'Progress: $progress%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: textDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            getStepDescription(label),
            style: TextStyle(
              fontSize: 12,
              color: textMuted,
            ),
          ),
        ],
      ),
    );
  }

  /*Widget _buildTabContent({required int index, required bool isIrrigationProgram, required bool conditionsLibraryIsNotEmpty}) {
    switch (index) {
      case 0:
        return SequenceScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, serialNumber: widget.serialNumber);
      case 1:
        return ScheduleScreen(serialNumber: widget.serialNumber,);
      case 2:
        return isIrrigationProgram
            ? conditionsLibraryIsNotEmpty
            ? ConditionsScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, serialNumber: widget.serialNumber, deviceId: widget.deviceId,)
            : const SelectionScreen()
            : WaterAndFertilizerScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, serialNumber: widget.serialNumber, isIrrigationProgram: isIrrigationProgram,);
      case 3:
        return isIrrigationProgram
            ? conditionsLibraryIsNotEmpty
            ? const SelectionScreen()
            : WaterAndFertilizerScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, serialNumber: widget.serialNumber, isIrrigationProgram: isIrrigationProgram,)
            : const NewAlarmScreen2();
      case 4:
        return isIrrigationProgram
            ? conditionsLibraryIsNotEmpty
            ? WaterAndFertilizerScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, serialNumber: widget.serialNumber, isIrrigationProgram: isIrrigationProgram,)
            : const NewAlarmScreen2()
            : AdditionalDataScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, deviceId: widget.deviceId, serialNumber: widget.serialNumber, toDashboard: widget.toDashboard, fromDealer: widget.fromDealer, programType: widget.programType, conditionsLibraryIsNotEmpty: widget.conditionsLibraryIsNotEmpty, isIrrigationProgram: isIrrigationProgram,);
      case 5:
        return isIrrigationProgram
            ? conditionsLibraryIsNotEmpty
            ? const NewAlarmScreen2()
            : AdditionalDataScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, deviceId: widget.deviceId, serialNumber: widget.serialNumber, toDashboard: widget.toDashboard, fromDealer: widget.fromDealer, programType: widget.programType, conditionsLibraryIsNotEmpty: widget.conditionsLibraryIsNotEmpty, isIrrigationProgram: isIrrigationProgram,)
            : PreviewScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, deviceId: widget.deviceId, serialNumber: widget.serialNumber, toDashboard: widget.toDashboard, fromDealer: widget.fromDealer, programType: widget.programType, conditionsLibraryIsNotEmpty: widget.conditionsLibraryIsNotEmpty,);
      case 6:
        return conditionsLibraryIsNotEmpty
            ? AdditionalDataScreen(userId: overAllPvd.userId, controllerId: widget.controllerId, deviceId: widget.deviceId, serialNumber: widget.serialNumber, toDashboard: widget.toDashboard, fromDealer: widget.fromDealer, programType: widget.programType, conditionsLibraryIsNotEmpty: widget.conditionsLibraryIsNotEmpty, isIrrigationProgram: isIrrigationProgram,)
            : PreviewScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, deviceId: widget.deviceId, serialNumber: widget.serialNumber, toDashboard: widget.toDashboard, fromDealer: widget.fromDealer, programType: widget.programType, conditionsLibraryIsNotEmpty: widget.conditionsLibraryIsNotEmpty,);
      case 7:
        return conditionsLibraryIsNotEmpty
            ? PreviewScreen(userId: overAllPvd.takeSharedUserId ? overAllPvd.sharedUserId : overAllPvd.userId, controllerId: widget.controllerId, deviceId: widget.deviceId, serialNumber: widget.serialNumber, toDashboard: widget.toDashboard, fromDealer: widget.fromDealer, programType: widget.programType, conditionsLibraryIsNotEmpty: widget.conditionsLibraryIsNotEmpty,)
            : Container();
      default:
        return Container();
    }
  }
}*/

  Widget _buildTabContent({
    required int index,
    required bool isIrrigationProgram,
    required bool conditionsLibraryIsNotEmpty,
  }) {
    if (index < 0 || index >= labels.length) {
      return const SizedBox();
    }

    final label = labels[index];
    Widget tabWidget;

    switch (label) {
      case 'Sequence':
        tabWidget = SequenceScreen(
          userId: widget.customerId,
          controllerId: widget.controllerId,
          serialNumber: widget.serialNumber,
          deviceId: widget.deviceId,
          modelId: widget.modelId,
        );
        break;
      case 'Schedule':
        tabWidget = ScheduleScreen(
          serialNumber: widget.serialNumber,
          modelId: widget.modelId,
        );
        break;
      case 'Conditions':
        tabWidget = ConditionsScreen(
          userId: widget.userId,
          controllerId: widget.controllerId,
          serialNumber: widget.serialNumber,
          deviceId: widget.deviceId,
          customerId: widget.customerId,
        );
        break;
      case 'Selection':
        tabWidget = SelectionScreen(
          modelId: widget.modelId,
          nodeList: widget.nodeList,
        );
        break;
      case 'Water & Fert':
      case 'Settings':
        tabWidget = WaterAndFertilizerScreen(
          userId: widget.customerId,
          controllerId: widget.controllerId,
          serialNumber: widget.serialNumber,
          isIrrigationProgram: isIrrigationProgram,
          modelId: widget.modelId,
        );
        break;
      case 'Alarm':
        tabWidget = AlarmScreen(
          modelId: widget.modelId,
        );
        break;
      case 'Additional':
        tabWidget = AdditionalDataScreen(
          userId: widget.userId,
          controllerId: widget.controllerId,
          deviceId: widget.deviceId,
          serialNumber: widget.serialNumber,
          toDashboard: widget.toDashboard,
          fromDealer: widget.fromDealer,
          programType: widget.programType,
          isIrrigationProgram: isIrrigationProgram,
          customerId: widget.customerId,
          groupId: widget.groupId,
          categoryId: widget.categoryId,
          modelId: widget.modelId,
          deviceName: widget.deviceName,
          categoryName: widget.categoryName,
        );
        break;
      case 'Preview':
        tabWidget = PreviewScreen(
          userId: widget.userId,
          controllerId: widget.controllerId,
          deviceId: widget.deviceId,
          serialNumber: widget.serialNumber,
          toDashboard: widget.toDashboard,
          fromDealer: widget.fromDealer,
          programType: widget.programType,
          customerId: widget.customerId,
          groupId: widget.groupId,
          categoryId: widget.categoryId,
          modelId: widget.modelId,
          deviceName: widget.deviceName,
          categoryName: widget.categoryName,
        );
        break;
      default:
        tabWidget = const SizedBox();
        break;
    }

    return IrrigationProgramMobileWrapper(
      child: tabWidget,
    );
  }

  Widget _buildActionButton({
    required String key,
    required IconData icon,
    required VoidCallback onPressed,
    required BuildContext context,
  }) {
    return MaterialButton(
      key: Key(key),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      color: Theme.of(context).primaryColor,
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Icon(icon, color: Colors.white),
      ),
    );
  }
}