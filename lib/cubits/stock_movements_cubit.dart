import 'dart:async';

import 'package:bloc/bloc.dart';

import '../repositories/stock_api.dart';
import '../repositories/stock_repository.dart';
import '../models/movements.dart';
import '../states/stock_movements_state.dart';

class StockMovementsCubit extends Cubit<StockMovementsState> {
  StockMovementsCubit(this._repository, this._expireSession)
    : super(const StockMovementsInitial()) {
    _connectionSubscription = _repository.connectionChanges.listen((
      hasNetwork,
    ) {
      if (hasNetwork || state is! StockMovementsLoading) unawaited(load());
    });
  }

  final StockRepository _repository;
  late final StreamSubscription<bool> _connectionSubscription;
  final Future<void> Function() _expireSession;
  String _query = '';
  int _request = 0;

  @override
  Future<void> close() async {
    await _connectionSubscription.cancel();
    await super.close();
  }

  Future<void> load() async {
    if (isClosed) return;
    final request = ++_request;
    emit(StockMovementsLoading(query: _query));
    try {
      final result = await _repository.movements();
      if (isClosed || request != _request) return;
      _show(
        result.snapshot.records,
        fromCache: result.fromCache,
        cacheWriteFailed: result.cacheWriteFailed,
      );
    } on StockOfflineException {
      if (isClosed || request != _request) return;
      emit(
        StockMovementsError(
          query: _query,
          message: 'Sem conexão. Ainda não há movimentações salvas neste dispositivo.',
        ),
      );
    } on UnauthorizedException {
      if (isClosed) return;
      emit(StockMovementsError(query: _query, message: 'Sessão expirada.'));
      await _expireSession();
    } catch (_) {
      if (isClosed || request != _request) return;
      emit(
        StockMovementsError(
          query: _query,
          message: 'Não foi possível carregar. Verifique sua conexão e tente novamente.',
        ),
      );
    }
  }

  void search(String query) {
    _query = query;
    final current = state;
    if (current is StockMovementsLoaded) {
      _show(
        current.movements,
        fromCache: current.fromCache,
        cacheWriteFailed: current.cacheWriteFailed,
      );
    }
  }

  void _show(
    List<Movement> movements, {
    required bool fromCache,
    required bool cacheWriteFailed,
  }) {
    final query = _query.toLowerCase();
    emit(
      StockMovementsLoaded(
        query: _query,
        movements: movements,
        fromCache: fromCache,
        cacheWriteFailed: cacheWriteFailed,
        visibleMovements: List.unmodifiable(
          movements.where(
            (m) => '${m.item.name} ${m.item.code} ${m.author} ${m.reason}'
                .toLowerCase()
                .contains(query),
          ),
        ),
      ),
    );
  }
}
