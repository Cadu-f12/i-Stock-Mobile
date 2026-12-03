import 'package:i_stock_mobile/repositories/stock_api.dart';

class FakeStockApi extends Api {
  FakeStockApi() : super('token', 'http://example.test');
  int balance = 10;
  bool failLoad = false;
  bool unauthorized = false;
  bool failHistory = false;
  bool emptyStock = false;
  bool failRefresh = false;
  int submissionCount = 0;
  Future<void>? pendingSubmission;
  bool failMovement = false;
  Map<String, dynamic>? submitted;
  @override
  Future<dynamic> request(String path, {Map<String, dynamic>? body}) async {
    if (unauthorized) throw UnauthorizedException();
    if (failHistory && path == '/movement' && body == null) {
      throw Exception('history unavailable');
    }
    if (failLoad && body == null) throw Exception('offline');
    if (path == '/pastilles') {
      if (emptyStock) return [];
      return [
        {
          'id': 1,
          'sku_code': 'PST-001',
          'description': 'CNMG',
          'current_balance': balance,
        },
      ];
    }
    if (path == '/movement/reasons') {
      return [
        {'id': 7, 'type': 'OUT', 'description': 'Uso'},
      ];
    }
    if (path == '/movement' && body == null) {
      return [
        {
          'quantity': submitted?['quantity'] ?? 2,
          'date_time': '2026-11-24T10:30:00',
          'pastille': {'id': 1, 'sku_code': 'PST-001', 'description': 'CNMG'},
          'reason': {'type': 'OUT', 'description': 'Uso'},
          'user': {'name': 'Marina'},
        },
      ];
    }
    if (path == '/movement') {
      submissionCount++;
      submitted = body;
      await pendingSubmission;
      if (failMovement) throw Exception('failed');
      if (failRefresh) failLoad = true;
      balance -= body!['quantity'] as int;
      return {};
    }
    throw StateError('Unexpected $path');
  }
}
