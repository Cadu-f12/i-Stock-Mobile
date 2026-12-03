import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cubits/login_cubit.dart';
import '../../cubits/stock_home_cubit.dart';
import '../../cubits/stock_movements_cubit.dart';
import '../../repositories/connectivity_monitor.dart';
import '../../repositories/local/stock_local_data_source.dart';
import '../../repositories/stock_api.dart';
import '../../repositories/stock_repository.dart';
import '../../states/login_state.dart';
import '../../states/stock_home_state.dart';
import '../stock_home.dart';

class StockSession extends StatefulWidget {
  const StockSession({
    super.key,
    required this.api,
    required this.userName,
    this.local,
    this.accountKey,
    this.createConnectivity,
    this.isSessionValid,
  });

  final Api api;
  final String userName;
  final StockLocalDataSource? local;
  final String? accountKey;
  final StockConnectivity Function()? createConnectivity;
  final bool Function()? isSessionValid;

  @override
  State<StockSession> createState() => _StockSessionState();
}

class _StockSessionState extends State<StockSession> {
  late final StockRepository _repository;
  late final LoginState _loginState;
  bool _expiring = false;

  @override
  void initState() {
    super.initState();
    _loginState = context.read<LoginCubit>().state;
    _repository = StockRepository(
      api: widget.api,
      connectivity: widget.createConnectivity?.call() ?? ConnectivityMonitor(),
      local: widget.local,
      accountKey: widget.accountKey,
      isSessionValid: widget.isSessionValid,
    );
  }

  @override
  void dispose() {
    unawaited(_repository.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final login = context.read<LoginCubit>();

    Future<void> expireSession() async {
      if (_expiring ||
          _loginState is! LoginLoaded ||
          !identical(login.state, _loginState)) {
        return;
      }
      _expiring = true;
      await login.signOut(expired: true);
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => StockHomeCubit(_repository, expireSession)..load(),
        ),
        BlocProvider(
          lazy: false,
          create: (_) =>
              StockMovementsCubit(_repository, expireSession)..load(),
        ),
      ],
      child: BlocListener<StockHomeCubit, StockHomeState>(
        listenWhen: (previous, current) =>
            current is StockHomeLoaded &&
            current.operation?.status == StockOperationStatus.confirmed &&
            (previous is! StockHomeLoaded ||
                previous.operation?.status != StockOperationStatus.confirmed),
        listener: (context, _) => context.read<StockMovementsCubit>().load(),
        child: StockHome(userName: widget.userName),
      ),
    );
  }
}
