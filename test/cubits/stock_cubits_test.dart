import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:i_stock_mobile/cubits/stock_home_cubit.dart';
import 'package:i_stock_mobile/cubits/stock_movements_cubit.dart';
import 'package:i_stock_mobile/repositories/stock_repository.dart';
import 'package:i_stock_mobile/states/stock_home_state.dart';
import 'package:i_stock_mobile/states/stock_movements_state.dart';

import '../helpers/stock_fake.dart';

void main() {
  late FakeStockApi api;
  late StockHomeCubit stock;
  late StockMovementsCubit history;
  late int expirations;

  setUp(() {
    api = FakeStockApi();
    expirations = 0;
    Future<void> expire() async => expirations++;
    final repository = StockRepository(
      api: api,
      connectivity: FakeStockConnectivity(),
    );
    addTearDown(repository.close);
    stock = StockHomeCubit(repository, expire);
    history = StockMovementsCubit(repository, expire);
    addTearDown(stock.close);
    addTearDown(history.close);
  });

  StockHomeLoaded loadedStock() => stock.state as StockHomeLoaded;

  Future<void> prepareWithdrawal() async {
    await stock.load();
    await stock.prepareMovement(loadedStock().items.single, false);
  }

  test('stock handles failure, empty data and search on retry', () async {
    expect(stock.state, isA<StockHomeInitial>());
    api.failLoad = true;
    final attempt = stock.load();
    expect(stock.state, isA<StockHomeLoading>());
    await attempt;
    expect(stock.state, isA<StockHomeError>());
    api.failLoad = false;
    api.emptyStock = true;
    await stock.load();
    expect(loadedStock().items, isEmpty);
    api.emptyStock = false;
    stock.search('pst-001');
    await stock.load();
    expect(loadedStock().visibleItems.single.name, 'CNMG');
    stock.search('missing');
    expect(loadedStock().visibleItems, isEmpty);
  });

  test(
    'history retries independently and keeps its search on reload',
    () async {
      api.failHistory = true;
      await history.load();
      expect(history.state, isA<StockMovementsError>());
      await stock.load();
      expect(loadedStock().items, hasLength(1));
      api.failHistory = false;
      history.search('marina');
      await history.load();
      expect(
        (history.state as StockMovementsLoaded).visibleMovements,
        hasLength(1),
      );
      history.search('missing');
      expect((history.state as StockMovementsLoaded).visibleMovements, isEmpty);
    },
  );

  test('both Cubits report unauthorized responses', () async {
    api.unauthorized = true;
    await stock.load();
    await history.load();
    expect(expirations, 2);
    expect((stock.state as StockHomeError).message, 'Sessão expirada.');
    expect((history.state as StockMovementsError).message, 'Sessão expirada.');
  });

  test('failed withdrawal preserves the form and can be retried', () async {
    await prepareWithdrawal();
    stock.quantityChanged('11');
    expect(loadedStock().operation!.exceedsBalance, isTrue);
    expect(await stock.submitMovement(), isFalse);
    expect(api.submissionCount, 0);
    stock.quantityChanged('3');
    api.failMovement = true;
    expect(await stock.submitMovement(), isFalse);
    expect(loadedStock().operation!.status, StockOperationStatus.error);
    expect(loadedStock().operation!.quantity, '3');
    expect(loadedStock().operation!.reasonId, 7);
    api.failMovement = false;
    expect(await stock.submitMovement(), isTrue);
    expect(loadedStock().items.single.quantity, 7);
  });

  test('a confirmed submission cannot be repeated if refresh fails', () async {
    await prepareWithdrawal();
    stock.quantityChanged('3');
    final pending = Completer<void>();
    api.pendingSubmission = pending.future;
    api.failRefresh = true;
    final first = stock.submitMovement();
    expect(loadedStock().operation!.status, StockOperationStatus.submitting);
    expect(await stock.submitMovement(), isFalse);
    pending.complete();
    expect(await first, isTrue);
    expect(stock.state, isA<StockHomeError>());
    expect(await stock.submitMovement(), isFalse);
    expect(api.submissionCount, 1);
  });
}
