import 'package:bloc/bloc.dart';

import '../models/stock_item.dart';
import '../repositories/stock_api.dart';
import '../states/stock_home_state.dart';

class StockHomeCubit extends Cubit<StockHomeState> {
  StockHomeCubit(this._api, this._expireSession)
    : super(const StockHomeInitial());

  final Api _api;
  final Future<void> Function() _expireSession;
  String _query = '';

  Future<void> load() async {
    if (isClosed || state is StockHomeLoading) return;
    final current = state;
    if (current is StockHomeLoaded &&
        current.operation != null &&
        current.operation!.status != StockOperationStatus.confirmed) {
      return;
    }
    emit(StockHomeLoading(query: _query));
    try {
      final items = List<StockItem>.unmodifiable(await _api.pastilles());
      if (!isClosed) _show(items);
    } on UnauthorizedException {
      if (isClosed) return;
      emit(StockHomeError(query: _query, message: 'Sessão expirada.'));
      await _expireSession();
    } catch (_) {
      if (isClosed) return;
      emit(
        StockHomeError(
          query: _query,
          message: 'Não foi possível carregar. Verifique sua conexão e tente novamente.',
        ),
      );
    }
  }

  void search(String query) {
    _query = query;
    final current = state;
    if (current is StockHomeLoaded) _show(current.items, current.operation);
  }

  void _show(List<StockItem> items, [StockOperation? operation]) {
    final query = _query.trim().toLowerCase();
    emit(
      StockHomeLoaded(
        query: _query,
        items: items,
        visibleItems: List.unmodifiable(
          items.where(
            (item) => '${item.name} ${item.code}'.toLowerCase().contains(query),
          ),
        ),
        operation: operation,
      ),
    );
  }

  Future<void> prepareMovement(StockItem item, bool incoming) async {
    final current = state;
    if (current is! StockHomeLoaded || current.operation != null) return;
    _show(
      current.items,
      StockOperation(
        item: item,
        incoming: incoming,
        status: StockOperationStatus.loadingReasons,
      ),
    );
    try {
      final response = await _api.request('/movement/reasons') as List;
      if (isClosed) return;
      final reasons = List<StockMovementReason>.unmodifiable(
        response
            .where((r) => r['type'] == (incoming ? 'IN' : 'OUT'))
            .map(
              (r) => StockMovementReason(
                r['id'] as int,
                r['description'] as String? ?? '',
              ),
            ),
      );
      _show(
        current.items,
        StockOperation(
          item: item,
          incoming: incoming,
          status: reasons.isEmpty
              ? StockOperationStatus.error
              : StockOperationStatus.editing,
          reasons: reasons,
          reasonId: reasons.length == 1 ? reasons.single.id : null,
          message: reasons.isEmpty
              ? 'Nenhum motivo disponível para esta movimentação.'
              : null,
        ),
      );
    } on UnauthorizedException {
      if (!isClosed) await _expireSession();
    } catch (_) {
      if (isClosed) return;
      _show(
        current.items,
        StockOperation(
          item: item,
          incoming: incoming,
          status: StockOperationStatus.error,
          message: 'Não foi possível carregar os motivos.',
        ),
      );
    }
  }

  void quantityChanged(String quantity) => _edit(quantity: quantity);
  void reasonChanged(int? reasonId) => _edit(reasonId: reasonId);

  void _edit({String? quantity, int? reasonId}) {
    final current = state;
    if (current is! StockHomeLoaded) return;
    final op = current.operation;
    if (op == null ||
        op.reasons.isEmpty ||
        (op.status != StockOperationStatus.editing &&
            op.status != StockOperationStatus.error))
      return;
    _show(
      current.items,
      StockOperation(
        item: op.item,
        incoming: op.incoming,
        status: StockOperationStatus.editing,
        reasons: op.reasons,
        reasonId: reasonId ?? op.reasonId,
        quantity: quantity ?? op.quantity,
      ),
    );
  }

  void cancelMovement() {
    final current = state;
    if (current is StockHomeLoaded &&
        current.operation?.status != StockOperationStatus.submitting) {
      _show(current.items);
    }
  }

  Future<bool> submitMovement() async {
    final current = state;
    if (current is! StockHomeLoaded) return false;
    final op = current.operation;
    if (op == null || !op.canSubmit) return false;

    void update(StockOperationStatus status, {String? message}) {
      _show(
        current.items,
        StockOperation(
          item: op.item,
          incoming: op.incoming,
          status: status,
          reasons: op.reasons,
          reasonId: op.reasonId,
          quantity: op.quantity,
          message: message,
        ),
      );
    }

    update(StockOperationStatus.submitting);
    try {
      await _api.request(
        '/movement',
        body: {
          'pastille': op.item.id,
          'reason_movement_id': op.reasonId,
          'quantity': op.amount,
        },
      );
    } on UnauthorizedException {
      if (!isClosed) await _expireSession();
      return false;
    } catch (_) {
      if (!isClosed) {
        update(
          StockOperationStatus.error,
          message: 'Não foi possível registrar a movimentação. Atualize o saldo e tente novamente.',
        );
      }
      return false;
    }
    if (isClosed) return false;
    update(StockOperationStatus.confirmed);
    await load();
    return !isClosed;
  }
}
