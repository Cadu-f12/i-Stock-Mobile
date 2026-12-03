import 'dart:async';

import 'package:bloc/bloc.dart';

import '../models/stock_item.dart';
import '../repositories/stock_api.dart';
import '../repositories/stock_repository.dart';
import '../states/stock_home_state.dart';

class StockHomeCubit extends Cubit<StockHomeState> {
  StockHomeCubit(this._repository, this._expireSession)
    : super(const StockHomeInitial()) {
    _connectionSubscription = _repository.connectionChanges.listen(
      _networkChanged,
    );
  }

  final StockRepository _repository;
  late final StreamSubscription<bool> _connectionSubscription;
  bool _refreshRequested = false;
  bool _apiUnavailable = false;
  bool _fromCache = false;
  bool _cacheWriteFailed = false;
  final Future<void> Function() _expireSession;
  String _query = '';

  void _networkChanged(bool hasNetwork) {
    if (isClosed) return;
    if (hasNetwork) _apiUnavailable = false;
    final current = state;
    if (current is StockHomeLoaded && current.operation != null) {
      _refreshRequested = true;
      _show(current.items, current.operation);
      return;
    }
    if (current is StockHomeLoading) {
      // Initial detection of an offline device is handled by the active load.
      if (hasNetwork) _refreshRequested = true;
      return;
    }
    unawaited(load());
  }

  @override
  Future<void> close() async {
    await _connectionSubscription.cancel();
    await super.close();
  }

  Future<void> load() async {
    if (isClosed || state is StockHomeLoading) return;
    final current = state;
    if (current is StockHomeLoaded &&
        current.operation != null &&
        current.operation!.status != StockOperationStatus.confirmed) {
      return;
    }
    _refreshRequested = false;
    emit(StockHomeLoading(query: _query));
    try {
      final result = await _repository.pastilles();
      if (isClosed) return;
      _fromCache = result.fromCache;
      _cacheWriteFailed = result.cacheWriteFailed;
      _apiUnavailable = false;
      _show(result.snapshot.records);
    } on StockOfflineException {
      if (isClosed) return;
      emit(
        StockHomeError(
          query: _query,
          message:
              'Sem conexão. Ainda não há pastilhas salvas neste dispositivo.',
        ),
      );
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
    } finally {
      if (!isClosed && _refreshRequested) await load();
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
        fromCache: _fromCache,
        cacheWriteFailed: _cacheWriteFailed,
        canMove: !_fromCache && !_apiUnavailable && _repository.hasNetwork,
      ),
    );
  }

  Future<void> prepareMovement(StockItem item, bool incoming) async {
    final current = state;
    if (current is! StockHomeLoaded ||
        current.operation != null ||
        !current.canMove ||
        !_repository.hasNetwork) {
      return;
    }
    _show(
      current.items,
      StockOperation(
        item: item,
        incoming: incoming,
        status: StockOperationStatus.loadingReasons,
      ),
    );
    try {
      final response = await _repository.movementReasons();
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
    } on StockOfflineException {
      if (isClosed) return;
      _apiUnavailable = true;
      _show(
        current.items,
        StockOperation(
          item: item,
          incoming: incoming,
          status: StockOperationStatus.error,
          message: 'Conecte-se ao servidor para movimentar o estoque.',
        ),
      );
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
            op.status != StockOperationStatus.error)) {
      return;
    }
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
        current.operation?.status != StockOperationStatus.submitting &&
        current.operation?.status != StockOperationStatus.loadingReasons) {
      _show(current.items);
      if (_refreshRequested) unawaited(load());
    }
  }

  Future<bool> submitMovement() async {
    final current = state;
    if (current is! StockHomeLoaded) return false;
    final op = current.operation;
    if (op == null ||
        !op.canSubmit ||
        !current.canMove ||
        !_repository.hasNetwork) {
      return false;
    }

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
      await _repository.submitMovement(
        pastilleId: op.item.id,
        reasonId: op.reasonId!,
        quantity: op.amount,
      );
    } on StockOfflineException {
      if (!isClosed) {
        _apiUnavailable = true;
        update(
          StockOperationStatus.error,
          message: 'Conecte-se ao servidor para movimentar o estoque.',
        );
      }
      return false;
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
