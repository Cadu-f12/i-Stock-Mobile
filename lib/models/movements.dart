import 'package:i_stock_mobile/models/stock_item.dart';

class Movement {
  const Movement(this.item, this.amount, this.date, this.author, this.reason);

  factory Movement.fromJson(Map<String, dynamic> json) {
    final reason = json['reason'] as Map<String, dynamic>?;
    final user = json['user'] as Map<String, dynamic>?;
    final quantity = json['quantity'] as int;
    return Movement(
      StockItem.fromJson(json['pastille'] as Map<String, dynamic>),
      reason?['type'] == 'OUT' ? -quantity : quantity,
      DateTime.parse(json['date_time'] as String).toLocal(),
      user?['name'] as String? ?? '',
      reason?['description'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'pastille': item.toJson(),
    'quantity': amount.abs(),
    'date_time': date.toUtc().toIso8601String(),
    'reason': {'type': amount < 0 ? 'OUT' : 'IN', 'description': reason},
    'user': {'name': author},
  };

  final StockItem item;
  final int amount;
  final DateTime date;
  final String author;
  final String reason;
}
