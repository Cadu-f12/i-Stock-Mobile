import 'dart:async';
import 'dart:io';

import '../models/movements.dart';
import '../models/stock_item.dart';
import 'connectivity_monitor.dart';
import 'local/stock_local_data_source.dart';
import 'stock_api.dart';

class StockRead<T> {
  const StockRead(
    this.snapshot, {
    this.fromCache = false,
    this.cacheWriteFailed = false,
  });

  final StockSnapshot<T> snapshot;
  final bool fromCache;
  final bool cacheWriteFailed;
}

class StockOfflineException implements Exception {
  const StockOfflineException();
}

class StockRepository {
  StockRepository({
    required this._api,
    required this._connectivity,
    this._local,
    this._accountKey,
    this._isSessionValid,
  });

  final Api _api;
  final StockConnectivity _connectivity;
  final StockLocalDataSource? _local;
  final String? _accountKey;
  final bool Function()? _isSessionValid;
  bool _closed = false;
  int _pastillesRequest = 0;
  int _movementsRequest = 0;

  bool get hasNetwork => _connectivity.hasNetwork;
  Stream<bool> get connectionChanges => _connectivity.changes;

  Future<StockRead<StockItem>> pastilles() {
    final request = ++_pastillesRequest;
    return _load(
      fetch: _api.pastilles,
      read: _local?.readPastilles,
      save: _local?.savePastilles,
      isLatest: () => request == _pastillesRequest,
    );
  }

  Future<StockRead<Movement>> movements() {
    final request = ++_movementsRequest;
    return _load(
      fetch: _api.movements,
      read: _local?.readMovements,
      save: _local?.saveMovements,
      isLatest: () => request == _movementsRequest,
    );
  }

  Future<StockRead<T>> _load<T>({
    required Future<List<T>> Function() fetch,
    required Future<StockSnapshot<T>?> Function(String)? read,
    required Future<void> Function(String, StockSnapshot<T>)? save,
    required bool Function() isLatest,
  }) async {
    final key = _accountKey;
    final StockSnapshot<T> fresh;
    try {
      await _requireNetwork();
      fresh = StockSnapshot(await fetch(), DateTime.now().toUtc());
      _requireSession();
    } on StockOfflineException {
      return _readOffline(key, read);
    } on SocketException {
      return _readOffline(key, read);
    } on TimeoutException {
      return _readOffline(key, read);
    }

    if (key != null && save != null && isLatest()) {
      try {
        await save(key, fresh);
      } on Exception {
        _requireSession();
        return StockRead(fresh, cacheWriteFailed: true);
      }
    }
    _requireSession();
    return StockRead(fresh);
  }

  Future<StockRead<T>> _readOffline<T>(
    String? key,
    Future<StockSnapshot<T>?> Function(String)? read,
  ) async {
    _requireSession();
    final cached = key == null || read == null ? null : await read(key);
    _requireSession();
    if (cached == null) throw const StockOfflineException();
    return StockRead(cached, fromCache: true);
  }

  Future<List<dynamic>> movementReasons() async {
    await _requireNetwork();
    try {
      final result = await _api.request('/movement/reasons') as List;
      _requireSession();
      return result;
    } on SocketException {
      throw const StockOfflineException();
    } on TimeoutException {
      throw const StockOfflineException();
    }
  }

  Future<void> submitMovement({
    required int pastilleId,
    required int reasonId,
    required int quantity,
  }) async {
    // Confirm the API is reachable before a write, even on Wi-Fi without internet.
    await movementReasons();
    await _requireNetwork();
    await _api.request(
      '/movement',
      body: {
        'pastille': pastilleId,
        'reason_movement_id': reasonId,
        'quantity': quantity,
      },
    );
    _requireSession();
  }

  Future<void> _requireNetwork() async {
    _requireSession();
    final available = await _connectivity.check();
    _requireSession();
    if (!available) throw const StockOfflineException();
  }

  void _requireSession() {
    if (_closed || _isSessionValid?.call() == false) {
      throw UnauthorizedException();
    }
  }

  Future<void> close() {
    _closed = true;
    return _connectivity.close();
  }
}
