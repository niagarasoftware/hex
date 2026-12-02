class Customer {
  final int userId;
  final String userName;
  final String countryCode;
  final String mobileNumber;
  final String dealerName;
  final String subdealerName;
  final List<String> hierarchy;

  Customer({
    required this.userId,
    required this.userName,
    required this.countryCode,
    required this.mobileNumber,
    this.dealerName = '',
    this.subdealerName = '',
    this.hierarchy = const [],
  });

  factory Customer.fromJson(Map<String, dynamic> json) {
    List<String> parsedHierarchy = [];

    if (json['hierarchy'] is List) {
      parsedHierarchy = (json['hierarchy'] as List)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (json['userHierarchy'] is List) {
      parsedHierarchy = (json['userHierarchy'] as List)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } else if (json['hierarchyNames'] is List) {
      parsedHierarchy = (json['hierarchyNames'] as List)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final dName = json['dealerName'] ??
        json['dealer_name'] ??
        json['parentDealer'] ??
        json['parentDealerName'] ??
        json['mainUserName'] ??
        '';
    final subName = json['subdealerName'] ??
        json['subdealer_name'] ??
        json['subDealerName'] ??
        '';
    final uName = json['userName'] ??
        json['name'] ??
        json['customerName'] ??
        '';

    final dealerStr = dName.toString().trim();
    final subdealerStr = subName.toString().trim();
    final userStr = uName.toString().trim();

    if (parsedHierarchy.isEmpty) {
      if (dealerStr.isNotEmpty) {
        parsedHierarchy.add(dealerStr);
      }
      if (subdealerStr.isNotEmpty && subdealerStr != dealerStr) {
        parsedHierarchy.add(subdealerStr);
      }
      if (userStr.isNotEmpty) {
        if (parsedHierarchy.isEmpty || parsedHierarchy.last != userStr) {
          parsedHierarchy.add(userStr);
        }
      }
    }

    return Customer(
      userId: json['userId'] ?? json['id'] ?? json['customerId'] ?? 0,
      userName: userStr,
      countryCode: (json['countryCode'] ?? json['country_code'] ?? '').toString(),
      mobileNumber: (json['mobileNumber'] ?? json['mobile'] ?? json['mobileNo'] ?? '').toString(),
      dealerName: dealerStr,
      subdealerName: subdealerStr,
      hierarchy: parsedHierarchy,
    );
  }

  String get fullMobileNumber => '$countryCode$mobileNumber';
}
