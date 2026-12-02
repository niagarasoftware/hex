class DashboardDealer {
  final String id;
  final int userId;
  final int customerId;
  final String name;
  final String mobile;
  final String email;
  final String city;
  final String countryCode;
  final int devicesSold;
  final DateTime lastSaleDate;
  final DateTime joinedDate;
  final bool isSubdealer;

  const DashboardDealer({
    required this.id,
    required this.userId,
    required this.customerId,
    required this.name,
    required this.mobile,
    required this.email,
    required this.city,
    this.countryCode = '91',
    required this.devicesSold,
    required this.lastSaleDate,
    required this.joinedDate,
    this.isSubdealer = false,
  });

  String get initials {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return 'D';

    final parts = cleanName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (parts.isNotEmpty && parts[0].isNotEmpty) {
      final firstPart = parts[0];
      return firstPart.substring(0, firstPart.length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'D';
  }
}
