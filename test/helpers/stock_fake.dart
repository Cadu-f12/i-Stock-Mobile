import 'dart:async';
import 'dart:io';

import 'package:i_stock_mobile/models/movements.dart';
import 'package:i_stock_mobile/models/stock_item.dart';
import 'package:i_stock_mobile/repositories/connectivity_monitor.dart';
import 'package:i_stock_mobile/repositories/local/stock_local_data_source.dart';
import 'package:i_stock_mobile/repositories/stock_api.dart';

class FakeStockApi extends Api {
  FakeStockApi() : super('token', 'http://example.test');
  int balance = 10;
  bool failLoad = false;
  bool loseTransport = false;
  bool loseTransportAfterSubmission = false;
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
    if (loseTransport) throw const SocketException('offline');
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
      if (loseTransportAfterSubmission) loseTransport = true;
      balance -= body!['quantity'] as int;
      return {};
    }
    throw StateError('Unexpected $path');
  }
}

class FakeStockConnectivity implements StockConnectivity {
  FakeStockConnectivity({this._hasNetwork = true});

  bool _hasNetwork;
  final _changes = StreamController<bool>.broadcast();

  @override
  bool get hasNetwork => _hasNetwork;

  @override
  Stream<bool> get changes => _changes.stream;

  void setNetwork(bool available) {
    _hasNetwork = available;
    _changes.add(available);
  }

  @override
  Future<bool> check() async => _hasNetwork;

  @override
  Future<void> close() => _changes.close();
}

class FakeStockCache implements StockLocalDataSource {
  final _pastilles = <String, StockSnapshot<StockItem>>{};
  final _movements = <String, StockSnapshot<Movement>>{};

  @override
  Future<StockSnapshot<StockItem>?> readPastilles(String accountKey) async =>
      _pastilles[accountKey];

  @override
  Future<StockSnapshot<Movement>?> readMovements(String accountKey) async =>
      _movements[accountKey];

  @override
  Future<void> savePastilles(
    String accountKey,
    StockSnapshot<StockItem> snapshot,
  ) async {
    _pastilles[accountKey] = snapshot;
  }

  @override
  Future<void> saveMovements(
    String accountKey,
    StockSnapshot<Movement> snapshot,
  ) async {
    _movements[accountKey] = snapshot;
  }
}
