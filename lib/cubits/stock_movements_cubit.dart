import 'package:bloc/bloc.dart';

import '../models/movements.dart';
import '../repositories/stock_api.dart';
import '../states/stock_movements_state.dart';

class StockMovementsCubit extends Cubit<StockMovementsState> {
  StockMovementsCubit(this._api, this._expireSession)
    : super(const StockMovementsInitial());

  final Api _api;
  final Future<void> Function() _expireSession;
  String _query = '';
  int _request = 0;

  Future<void> load() async {
    if (isClosed) return;
    final request = ++_request;
    emit(StockMovementsLoading(query: _query));
    try {
      final movements = List<Movement>.unmodifiable(await _api.movements());
      if (!isClosed && request == _request) _show(movements);
    } on UnauthorizedException {
      if (isClosed || request != _request) return;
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
    if (current is StockMovementsLoaded) _show(current.movements);
  }

  void _show(List<Movement> movements) {
    final query = _query.toLowerCase();
    emit(
      StockMovementsLoaded(
        query: _query,
        movements: movements,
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
