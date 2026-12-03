import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_stock_mobile/cubits/login_cubit.dart';
import 'package:i_stock_mobile/models/login_credentials.dart';
import 'package:i_stock_mobile/models/login_session.dart';
import 'package:i_stock_mobile/repositories/login_repository.dart';
import 'package:i_stock_mobile/repositories/stock_api.dart';
import 'package:i_stock_mobile/views/stock_home.dart';

import 'helpers/auth_fakes.dart';

class FakeLogin implements LoginRepository {
  @override
  Future<LoginSession> login(LoginCredentials credentials) =>
      throw UnimplementedError();
}

class FakeStockApi extends Api {
  FakeStockApi() : super('token', 'http://example.test');
  int balance = 10;
  bool failLoad = false;
  bool failMovement = false;
  Map<String, dynamic>? submitted;
  @override
  Future<dynamic> request(String path, {Map<String, dynamic>? body}) async {
    if (failLoad && body == null) throw Exception('offline');
    if (path == '/pastilles') {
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
          'quantity': 2,
          'date_time': '2026-11-24T10:30:00',
          'pastille': {'id': 1, 'sku_code': 'PST-001', 'description': 'CNMG'},
          'reason': {'type': 'OUT', 'description': 'Uso'},
          'user': {'name': 'Marina'},
        },
      ];
    }
    if (path == '/movement') {
      submitted = body;
      if (failMovement) throw Exception('failed');
      balance -= body!['quantity'] as int;
      return {};
    }
    throw StateError('Unexpected $path');
  }
}

Future<void> showStock(WidgetTester tester, FakeStockApi api) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    BlocProvider<LoginCubit>(
      create: (_) => makeLoginCubit(FakeLogin()),
      child: MaterialApp(
        home: StockHome(api: api, userName: 'Marina'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('loads stock and searches history by reason', (tester) async {
    final api = FakeStockApi();
    await showStock(tester, api);
    expect(find.text('CNMG'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Uso');
    expect(find.text('CNMG'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump();
    expect(find.text('Nenhuma movimentação'), findsOneWidget);
  });

  testWidgets('validates withdrawal and updates only after server success', (
    tester,
  ) async {
    final api = FakeStockApi();
    await showStock(tester, api);
    await tester.tap(find.text('−  Saída'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '11');
    await tester.pump();
    expect(find.textContaining('Saldo insuficiente'), findsOneWidget);
    expect(api.submitted, isNull);
    await tester.enterText(find.byType(TextField), '3');
    await tester.pump();
    await tester.tap(find.text('Confirmar saída de 3 un.'));
    await tester.pumpAndSettle();
    expect(api.submitted, {
      'pastille': 1,
      'reason_movement_id': 7,
      'quantity': 3,
    });
    expect(find.text('7 unidades'), findsOneWidget);
  });

  testWidgets('load failure can be retried', (tester) async {
    final api = FakeStockApi()..failLoad = true;
    await showStock(tester, api);
    expect(find.textContaining('Não foi possível carregar'), findsOneWidget);
    api.failLoad = false;
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(find.text('CNMG'), findsOneWidget);
  });

  testWidgets('failed withdrawal preserves quantity and balance', (
    tester,
  ) async {
    final api = FakeStockApi()..failMovement = true;
    await showStock(tester, api);
    await tester.tap(find.text('−  Saída'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '3');
    await tester.pump();
    await tester.tap(find.text('Confirmar saída de 3 un.'));
    await tester.pump();
    expect(find.textContaining('Não foi possível registrar'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '3',
    );
    expect(api.balance, 10);
    expect(find.text('Saída registrada'), findsNothing);
  });
}
