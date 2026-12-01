class StockItem {
  const StockItem(this.code, this.name, this.quantity, this.id);

  factory StockItem.fromJson(Map<String, dynamic> json) => StockItem(
    json['sku_code'] as String? ?? '',
    json['description'] as String? ?? '',
    json['current_balance'] as int? ?? 0,
    json['id'] as int,
  );

  final String code;
  final String name;
  final int quantity;
  final int id;
}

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

  final StockItem item;
  final int amount;
  final DateTime date;
  final String author;
  final String reason;
}
