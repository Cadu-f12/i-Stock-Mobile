import '../models/stock_item.dart';

abstract class StockHomeState {
  const StockHomeState({this.query = ''});

  final String query;
}

class StockHomeInitial extends StockHomeState {
  const StockHomeInitial();
}

class StockHomeLoading extends StockHomeState {
  const StockHomeLoading({super.query});
}

class StockHomeError extends StockHomeState {
  const StockHomeError({super.query, required this.message});

  final String message;
}

class StockHomeLoaded extends StockHomeState {
  const StockHomeLoaded({
    super.query,
    required this.items,
    required this.visibleItems,
    this.operation,
    this.fromCache = false,
    this.cacheWriteFailed = false,
    this.canMove = true,
  });

  final List<StockItem> items;
  final List<StockItem> visibleItems;
  final StockOperation? operation;
  final bool fromCache;
  final bool cacheWriteFailed;
  final bool canMove;
}

enum StockOperationStatus {
  loadingReasons,
  editing,
  submitting,
  confirmed,
  error,
}

class StockMovementReason {
  const StockMovementReason(this.id, this.description);

  final int id;
  final String description;
}

class StockOperation {
  const StockOperation({
    required this.item,
    required this.incoming,
    required this.status,
    this.reasons = const [],
    this.reasonId,
    this.quantity = '',
    this.message,
  });

  final StockItem item;
  final bool incoming;
  final StockOperationStatus status;
  final List<StockMovementReason> reasons;
  final int? reasonId;
  final String quantity;
  final String? message;

  int get amount => int.tryParse(quantity) ?? 0;
  bool get exceedsBalance => !incoming && amount > item.quantity;
  bool get canSubmit =>
      (status == StockOperationStatus.editing ||
          status == StockOperationStatus.error) &&
      amount > 0 &&
      !exceedsBalance &&
      reasons.any((reason) => reason.id == reasonId);
}
