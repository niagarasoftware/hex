enum DealerStatus { active, idle, newStatus }

class Dealer {
  final String id;
  final String name;
  final String mobile;
  final String email;
  final String city;
  final int devicesSold;
  final DateTime lastSaleDate;
  final DateTime joinedDate;

  const Dealer({
    required this.id,
    required this.name,
    required this.mobile,
    required this.email,
    required this.city,
    required this.devicesSold,
    required this.lastSaleDate,
    required this.joinedDate,
  });

  /// Status rule:
  /// - Idle: lastSaleDate older than 30 days from now
  /// - New: joinedDate within current month
  /// - Active: otherwise
  DealerStatus get status {
    final now = DateTime.now();
    final differenceDays = now.difference(lastSaleDate).inDays;
    if (differenceDays > 30) {
      return DealerStatus.idle;
    }
    if (joinedDate.year == now.year && joinedDate.month == now.month) {
      return DealerStatus.newStatus;
    }
    return DealerStatus.active;
  }

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    } else if (name.isNotEmpty) {
      return name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
    }
    return 'D';
  }
}
