class CustomerListModel {
  CustomerListModel({
    this.id = 0,
    this.name = '',
    this.countryCode = '',
    this.mobileNumber = '',
    this.emailId = '',
    this.serviceRequestCount = 0,
    this.criticalAlarmCount = 0,
    this.configPermission = false,
    this.isSubdealer = '0',
  });

  int id, serviceRequestCount, criticalAlarmCount;
  String name, countryCode, mobileNumber, emailId;
  bool configPermission;
  String isSubdealer;

  factory CustomerListModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['userId'] ?? json['id'] ?? json['customerId'] ?? 0;
    final int parsedId = rawId is int ? rawId : (int.tryParse(rawId?.toString() ?? '') ?? 0);

    final rawName = json['userName'] ?? json['name'] ?? json['customerName'] ?? json['dealerName'] ?? '';
    final String parsedName = rawName?.toString().trim() ?? '';

    final rawCountryCode = json['countryCode'] ?? json['country_code'] ?? '';
    final rawMobile = json['mobileNumber'] ?? json['mobile'] ?? json['mobileNo'] ?? json['phone'] ?? '';
    final rawEmail = json['emailId'] ?? json['email'] ?? json['email_id'] ?? '';

    final rawServiceCount = json['serviceRequestCount'] ?? json['serviceCount'] ?? 0;
    final int parsedServiceCount = rawServiceCount is int ? rawServiceCount : (int.tryParse(rawServiceCount?.toString() ?? '') ?? 0);

    final rawAlarmCount = json['criticalAlarmCount'] ?? json['alarmCount'] ?? 0;
    final int parsedAlarmCount = rawAlarmCount is int ? rawAlarmCount : (int.tryParse(rawAlarmCount?.toString() ?? '') ?? 0);

    final rawSubdealer = json['isSubdealer'] ?? json['is_subdealer'] ?? json['isSubDealer'] ?? '0';

    return CustomerListModel(
      id: parsedId,
      name: parsedName.isNotEmpty ? parsedName : 'User $parsedId',
      countryCode: rawCountryCode?.toString() ?? '',
      mobileNumber: rawMobile?.toString() ?? '',
      emailId: rawEmail?.toString() ?? '',
      serviceRequestCount: parsedServiceCount,
      criticalAlarmCount: parsedAlarmCount,
      isSubdealer: rawSubdealer?.toString() ?? '0',
    );
  }

  factory CustomerListModel.fake() {
    return CustomerListModel(
      id: 0,
      name: 'Loading...',
      emailId: 'loading@example.com',
      mobileNumber: '0000000000',
      countryCode: '00',
    );
  }

  Map<String, dynamic> toJson() => {
    'userId': id,
    'userName': name,
    'countryCode': countryCode,
    'mobileNumber': mobileNumber,
    'emailId': emailId,
    'serviceRequestCount': serviceRequestCount,
    'criticalAlarmCount': criticalAlarmCount,
    'isSubdealer': isSubdealer,
  };
}
