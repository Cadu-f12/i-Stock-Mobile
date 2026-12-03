class StockItem {
  const StockItem(this.code, this.name, this.quantity, this.id);

  factory StockItem.fromJson(Map<String, dynamic> json) => StockItem(
    json['sku_code'] as String? ?? '',
    json['description'] as String? ?? '',
    json['current_balance'] as int? ?? 0,
    json['id'] as int,
  );

  Map<String, dynamic> toJson() => {
    'sku_code': code,
    'description': name,
    'current_balance': quantity,
    'id': id,
  };

  final String code;
  final String name;
  final int quantity;
  final int id;
}
