import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:i_stock_mobile/cubits/stock_home_cubit.dart';
import 'package:i_stock_mobile/cubits/stock_movements_cubit.dart';
import 'package:i_stock_mobile/models/login_credentials.dart';
import 'package:i_stock_mobile/models/login_session.dart';
import 'package:i_stock_mobile/models/stock_cache_account.dart';
import 'package:i_stock_mobile/models/stored_session.dart';
import 'package:i_stock_mobile/repositories/local/app_database.dart';
import 'package:i_stock_mobile/repositories/local/stock_local_data_source.dart';
import 'package:i_stock_mobile/repositories/login_repository.dart';
import 'package:i_stock_mobile/repositories/stock_api.dart';
import 'package:i_stock_mobile/repositories/stock_repository.dart';
import 'package:i_stock_mobile/states/login_state.dart';
import 'package:i_stock_mobile/states/stock_home_state.dart';
import 'package:i_stock_mobile/states/stock_movements_state.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/auth_fakes.dart';
import '../helpers/stock_fake.dart';

class TestLoginRepository implements LoginRepository {
  int attempts = 0;

  @override
  Future<LoginSession> login(LoginCredentials credentials) async {
    attempts++;
    return const LoginSession(accessToken: 'test-token', tokenType: 'Bearer');
  }
}

void main() {
  final apiBase = Uri.parse('https://api.example.test');
  final account = StockCacheAccount.fromLogin(
    apiBase,
    'marina@example.test',
  ).key;
  final otherAccount = StockCacheAccount.fromLogin(
    apiBase,
    'other@example.test',
  ).key;
  late Directory directory;
  late String filePath;
  late AppDatabase database;
  late StockLocalDataSource local;
  late FakeStockApi api;

  AppDatabase openDatabase() =>
      AppDatabase(factory: databaseFactoryFfi, filePath: filePath);

  StockRepository makeRepository(
    FakeStockConnectivity connectivity, {
    String? key,
    bool Function()? isSessionValid,
  }) {
    final repository = StockRepository(
      api: api,
      connectivity: connectivity,
      local: local,
      accountKey: key ?? account,
      isSessionValid: isSessionValid,
    );
    addTearDown(repository.close);
    return repository;
  }

  setUpAll(sqfliteFfiInit);
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('istock-test-');
    filePath = path.join(directory.path, 'stock.db');
    database = openDatabase();
    local = StockLocalDataSource(database);
    api = FakeStockApi();
  });
  tearDown(() async {
    await database.close();
    await directory.delete(recursive: true);
  });

  test(
    'replacing a snapshot keeps saved empty data distinct from no cache',
    () async {
      final repository = makeRepository(FakeStockConnectivity());
      expect(await local.readPastilles(account), isNull);
      expect(
        (await repository.pastilles()).snapshot.records.single.quantity,
        10,
      );
      final original = (await local.readPastilles(account))!;
      expect(original.syncedAt.isUtc, isTrue);
      expect(await local.readPastilles(otherAccount), isNull);

      api.emptyStock = true;
      await repository.pastilles();
      expect((await local.readPastilles(account))?.records, isEmpty);
      expect(await local.readPastilles(otherAccount), isNull);
    },
  );

  test('a failed transaction keeps the previous snapshot', () async {
    final repository = makeRepository(FakeStockConnectivity());
    await repository.pastilles();
    final connection = await database.connection;
    await connection.execute('''
      CREATE TRIGGER reject_snapshot
      BEFORE INSERT ON stock_snapshots
      BEGIN
        SELECT RAISE(ABORT, 'test failure');
      END
    ''');
    api.balance = 20;
    final result = await repository.pastilles();
    expect(result.snapshot.records.single.quantity, 20);
    expect(result.cacheWriteFailed, isTrue);
    expect((await local.readPastilles(account))?.records.single.quantity, 10);
  });

  test(
    'biometric unlock after reopening reads only this account offline',
    () async {
      final store = FakeSessionStore();
      final authenticator = FakeDeviceAuthenticator()..enrolled = true;
      final authApi = TestLoginRepository();
      var now = DateTime.utc(2026, 12, 3);
      final initialLogin = makeLoginCubit(
        authApi,
        store: store,
        authenticator: authenticator,
        now: () => now,
        apiBaseUri: apiBase,
      );
      addTearDown(initialLogin.close);
      initialLogin.emailChanged(' Marina@Example.Test ');
      initialLogin.passwordChanged('test-password');
      await initialLogin.submit();
      expect((initialLogin.state as LoginLoaded).stockCacheKey, account);
      expect(await initialLogin.enableBiometrics(), isTrue);

      final remote = makeRepository(FakeStockConnectivity());
      await remote.pastilles();
      await remote.movements();
      api.balance = 99;
      await makeRepository(
        FakeStockConnectivity(),
        key: otherAccount,
      ).pastilles();
      await database.close();
      database = openDatabase();
      local = StockLocalDataSource(database);

      now = now.add(const Duration(minutes: 5));
      final reopenedLogin = makeLoginCubit(
        authApi,
        store: store,
        authenticator: authenticator,
        now: () => now,
        apiBaseUri: apiBase,
      );
      addTearDown(reopenedLogin.close);
      await reopenedLogin.initialize();
      await reopenedLogin.unlockWithBiometrics();
      final restored = reopenedLogin.state as LoginLoaded;
      expect(restored.stockCacheKey, account);
      expect(authApi.attempts, 1);

      final offline = makeRepository(
        FakeStockConnectivity(hasNetwork: false),
        key: restored.stockCacheKey,
        isSessionValid: () => reopenedLogin.hasValidSession,
      );
      final stock = StockHomeCubit(offline, () async {});
      final history = StockMovementsCubit(offline, () async {});
      addTearDown(stock.close);
      addTearDown(history.close);
      await stock.load();
      await history.load();
      stock.search('pst-001');
      history.search('marina');
      final stockState = stock.state as StockHomeLoaded;
      final historyState = history.state as StockMovementsLoaded;
      expect(stockState.fromCache, isTrue);
      expect(stockState.canMove, isFalse);
      expect(stockState.visibleItems.single.quantity, 10);
      expect(historyState.fromCache, isTrue);
      expect(historyState.visibleMovements.single.amount, -2);

      now = now.add(const Duration(minutes: 11));
      await expectLater(
        offline.pastilles(),
        throwsA(isA<UnauthorizedException>()),
      );
      reopenedLogin.lock();
      await reopenedLogin.initialize();
      expect(reopenedLogin.state, isA<LoginInitial>());
      expect(reopenedLogin.state.canUnlock, isFalse);
      expect((await local.readPastilles(account))?.records.single.quantity, 10);
    },
  );

  test(
    'transport failure falls back but authorization failure does not',
    () async {
      final repository = makeRepository(FakeStockConnectivity());
      await repository.movements();
      api.loseTransport = true;
      expect((await repository.movements()).fromCache, isTrue);
      await expectLater(
        repository.pastilles(),
        throwsA(isA<StockOfflineException>()),
      );
      api.loseTransport = false;
      api.unauthorized = true;
      await expectLater(
        repository.movements(),
        throwsA(isA<UnauthorizedException>()),
      );
    },
  );

  test('reconnecting refreshes both datasets and keeps the search', () async {
    final fixture = FakeStockConnectivity();
    final repository = makeRepository(fixture);
    final stock = StockHomeCubit(repository, () async {});
    final history = StockMovementsCubit(repository, () async {});
    addTearDown(stock.close);
    addTearDown(history.close);
    await stock.load();
    await history.load();
    stock.search('CNMG');
    history.search('Uso');

    final offlineStock = stock.stream.firstWhere(
      (state) => state is StockHomeLoaded && state.fromCache,
    );
    final offlineHistory = history.stream.firstWhere(
      (state) => state is StockMovementsLoaded && state.fromCache,
    );
    fixture.setNetwork(false);
    await Future.wait([offlineStock, offlineHistory]);

    api.balance = 22;
    final onlineStock = stock.stream.firstWhere(
      (state) => state is StockHomeLoaded && !state.fromCache,
    );
    final onlineHistory = history.stream.firstWhere(
      (state) => state is StockMovementsLoaded && !state.fromCache,
    );
    fixture.setNetwork(true);
    expect(
      ((await onlineStock) as StockHomeLoaded).visibleItems.single.quantity,
      22,
    );
    expect(((await onlineHistory) as StockMovementsLoaded).query, 'Uso');
    expect((await local.readPastilles(account))?.records.single.quantity, 22);
  });

  test('lost transport blocks writes and a failed refresh never resends a confirmed write', () async {
    final repository = makeRepository(FakeStockConnectivity());
    final stock = StockHomeCubit(repository, () async {});
    addTearDown(stock.close);
    await stock.load();
    final item = (stock.state as StockHomeLoaded).items.single;
    await stock.prepareMovement(item, false);
    stock.quantityChanged('1');

    api.loseTransport = true;
    expect(await stock.submitMovement(), isFalse);
    expect(api.submissionCount, 0);
    stock.cancelMovement();

    api.loseTransport = false;
    await stock.load();
    await stock.prepareMovement(item, false);
    stock.quantityChanged('1');
    api.loseTransportAfterSubmission = true;
    expect(await stock.submitMovement(), isTrue);
    expect((stock.state as StockHomeLoaded).fromCache, isTrue);
    expect(await stock.submitMovement(), isFalse);
    expect(api.submissionCount, 1);
    expect((await local.readPastilles(account))?.records.single.quantity, 10);
  });

  test('a saved session without an account key can still unlock', () async {
    final store = FakeSessionStore()
      ..saved = StoredSession(
        const LoginSession(accessToken: 'legacy', tokenType: 'Bearer'),
        DateTime.utc(2026, 12, 3, 12, 15),
      );
    final login = makeLoginCubit(
      TestLoginRepository(),
      store: store,
      authenticator: FakeDeviceAuthenticator()..enrolled = true,
      now: () => DateTime.utc(2026, 12, 3, 12),
      apiBaseUri: apiBase,
    );
    addTearDown(login.close);
    await login.initialize();
    await login.unlockWithBiometrics();
    expect((login.state as LoginLoaded).stockCacheKey, isNull);
  });
}
