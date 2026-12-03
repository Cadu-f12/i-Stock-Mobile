import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:i_stock_mobile/cubits/login_cubit.dart';
import 'package:i_stock_mobile/models/login_credentials.dart';
import 'package:i_stock_mobile/models/login_session.dart';
import 'package:i_stock_mobile/repositories/login_repository.dart';
import 'package:i_stock_mobile/repositories/local/stock_local_data_source.dart';
import 'package:i_stock_mobile/views/widgets/stock_session.dart';
import 'package:i_stock_mobile/views/stock_movements.dart';

import 'helpers/auth_fakes.dart';
import 'helpers/stock_fake.dart';

class FakeLogin implements LoginRepository {
  @override
  Future<LoginSession> login(LoginCredentials credentials) =>
      throw UnimplementedError();
}

Future<void> showStock(
  WidgetTester tester,
  FakeStockApi api, {
  FakeStockConnectivity? connectivity,
  StockLocalDataSource? local,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    BlocProvider<LoginCubit>(
      create: (_) => makeLoginCubit(FakeLogin()),
      child: MaterialApp(
        home: StockSession(
          api: api,
          userName: 'Marina',
          createConnectivity: () => connectivity ?? FakeStockConnectivity(),
          local: local,
          accountKey: 'marina',
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final quantityField = find.descendant(
  of: find.byType(BottomSheet),
  matching: find.byType(TextField),
);

void main() {
  testWidgets('searches pastilles by name and code', (tester) async {
    await showStock(tester, FakeStockApi());
    final search = find.byKey(const ValueKey('stock-search'));
    await tester.enterText(search, 'pst-001');
    await tester.pump();
    expect(find.text('CNMG'), findsOneWidget);
    await tester.enterText(search, 'missing');
    await tester.pump();
    expect(find.text('Nenhuma pastilha encontrada'), findsOneWidget);
  });

  testWidgets('loads stock and searches history by reason', (tester) async {
    final api = FakeStockApi();
    await showStock(tester, api);
    expect(find.text('CNMG'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
    expect(find.byType(StockMovements), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Uso');
    await tester.pump();
    expect(find.text('CNMG'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump();
    expect(find.text('Nenhuma movimentação'), findsOneWidget);
    await tester.tap(find.text('Pastilhas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
    expect(find.text('missing'), findsOneWidget);
    expect(find.text('Nenhuma movimentação'), findsOneWidget);
  });

  testWidgets('validates withdrawal and updates only after server success', (
    tester,
  ) async {
    final api = FakeStockApi();
    await showStock(tester, api);
    await tester.tap(find.text('−  Saída'));
    await tester.pumpAndSettle();
    await tester.enterText(quantityField, '11');
    await tester.pump();
    expect(find.textContaining('Saldo insuficiente'), findsOneWidget);
    expect(api.submitted, isNull);
    await tester.enterText(quantityField, '3');
    await tester.pump();
    await tester.tap(find.text('Confirmar saída de 3 un.'));
    await tester.pumpAndSettle();
    expect(api.submitted, {
      'pastille': 1,
      'reason_movement_id': 7,
      'quantity': 3,
    });
    expect(find.text('7 unidades'), findsOneWidget);
    await tester.tap(find.text('Concluir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
    expect(find.text('−3'), findsOneWidget);
  });

  testWidgets('success sheet scrolls on a short viewport without overflow', (
    tester,
  ) async {
    await showStock(tester, FakeStockApi());
    await tester.tap(find.text('−  Saída'));
    await tester.pumpAndSettle();
    await tester.enterText(quantityField, '1');
    await tester.pump();
    await tester.tap(find.text('Confirmar saída de 1 un.'));
    await tester.pumpAndSettle();

    expect(find.text('Saída registrada'), findsOneWidget);
    tester.view.physicalSize = const Size(720, 1200);
    tester.view.devicePixelRatio = 2;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Concluir'));
    await tester.pumpAndSettle();
    expect(find.text('Concluir'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Concluir'));
    await tester.pumpAndSettle();
    expect(find.text('Saída registrada'), findsNothing);
  });

  testWidgets('losing connection disables an open movement form', (
    tester,
  ) async {
    final api = FakeStockApi();
    final connectivity = FakeStockConnectivity();
    await showStock(tester, api, connectivity: connectivity);

    await tester.tap(find.text('−  Saída'));
    await tester.pumpAndSettle();
    await tester.enterText(quantityField, '3');
    await tester.pump();
    connectivity.setNetwork(false);
    await tester.pumpAndSettle();

    final confirm = find.widgetWithText(
      FilledButton,
      'Confirmar saída de 3 un.',
    );
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(api.submissionCount, 0);
  });

  testWidgets('shows cached records and blocks stock actions offline', (
    tester,
  ) async {
    final api = FakeStockApi();
    final local = FakeStockCache();
    final now = DateTime.now().toUtc();
    await local.savePastilles(
      'marina',
      StockSnapshot(await api.pastilles(), now),
    );
    await local.saveMovements(
      'marina',
      StockSnapshot(await api.movements(), now),
    );

    await showStock(
      tester,
      api,
      connectivity: FakeStockConnectivity(hasNetwork: false),
      local: local,
    );
    expect(
      find.text('Sem conexão. Exibindo pastilhas salvas.'),
      findsOneWidget,
    );
    expect(find.text('CNMG'), findsOneWidget);
    final entry = find.widgetWithText(FilledButton, '＋  Entrada');
    final withdrawal = find.widgetWithText(OutlinedButton, '−  Saída');
    expect(tester.widget<FilledButton>(entry).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(withdrawal).onPressed, isNull);

    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
    expect(
      find.text('Sem conexão. Exibindo movimentações salvas.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'Uso');
    await tester.pump();
    expect(find.text('CNMG'), findsOneWidget);
    expect(api.submissionCount, 0);
  });

  testWidgets('history failure does not hide pastilles', (tester) async {
    await showStock(tester, FakeStockApi()..failHistory = true);
    expect(find.text('CNMG'), findsOneWidget);
    await tester.tap(find.text('Histórico'));
    await tester.pumpAndSettle();
    expect(find.text('Tentar novamente'), findsOneWidget);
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
    await tester.enterText(quantityField, '3');
    await tester.pump();
    await tester.tap(find.text('Confirmar saída de 3 un.'));
    await tester.pump();
    expect(find.textContaining('Não foi possível registrar'), findsOneWidget);
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: quantityField,
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      '3',
    );
    expect(api.balance, 10);
    expect(find.text('Saída registrada'), findsNothing);
  });
}
