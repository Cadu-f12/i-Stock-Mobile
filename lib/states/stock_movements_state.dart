import '../models/movements.dart';

abstract class StockMovementsState {
  const StockMovementsState({this.query = ''});

  final String query;
}

class StockMovementsInitial extends StockMovementsState {
  const StockMovementsInitial();
}

class StockMovementsLoading extends StockMovementsState {
  const StockMovementsLoading({super.query});
}

class StockMovementsError extends StockMovementsState {
  const StockMovementsError({super.query, required this.message});

  final String message;
}

class StockMovementsLoaded extends StockMovementsState {
  const StockMovementsLoaded({
    super.query,
    required this.movements,
    required this.visibleMovements,
    this.fromCache = false,
    this.cacheWriteFailed = false,
  });

  final List<Movement> movements;
  final List<Movement> visibleMovements;
  final bool fromCache;
  final bool cacheWriteFailed;
}
