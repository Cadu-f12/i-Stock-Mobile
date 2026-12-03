import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

abstract interface class StockConnectivity {
  bool get hasNetwork;
  Stream<bool> get changes;
  Future<bool> check();
  Future<void> close();
}

class ConnectivityMonitor implements StockConnectivity {
  ConnectivityMonitor() {
    _subscription = _connectivity.onConnectivityChanged.listen(
      (results) {
        _networkRevision++;
        _update(results);
      },
      onError: (Object error) {
        // API transport errors still determine reachability.
      },
    );
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  final _connectivity = Connectivity();
  final _changes = StreamController<bool>.broadcast();
  late final StreamSubscription<List<ConnectivityResult>> _subscription;
  late final AppLifecycleListener _lifecycle;
  bool _hasNetwork = true;
  bool _closed = false;
  int _networkRevision = 0;
  Future<bool>? _pendingCheck;

  @override
  bool get hasNetwork => _hasNetwork;

  @override
  Stream<bool> get changes => _changes.stream;

  Future<void> _onResume() async {
    final wasOnline = _hasNetwork;
    final isOnline = await check();
    if (!_closed && wasOnline && isOnline) _changes.add(true);
  }

  @override
  Future<bool> check() => _pendingCheck ??= _check().whenComplete(() {
    _pendingCheck = null;
  });

  Future<bool> _check() async {
    final revision = _networkRevision;
    try {
      final results = await _connectivity.checkConnectivity();
      if (revision == _networkRevision) _update(results);
    } on PlatformException {
      // Let the API request determine reachability if the plugin fails.
    } on MissingPluginException {
      // The native plugin may be unavailable on non-mobile test targets.
    }
    return _hasNetwork;
  }

  void _update(List<ConnectivityResult> results) {
    if (_closed) return;
    final available = results.any(
      (result) => result != ConnectivityResult.none,
    );
    if (available == _hasNetwork) return;
    _hasNetwork = available;
    _changes.add(available);
  }

  @override
  Future<void> close() async {
    _closed = true;
    _lifecycle.dispose();
    await _subscription.cancel();
    await _changes.close();
  }
}
