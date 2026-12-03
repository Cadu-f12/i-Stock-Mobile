import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cubits/login_cubit.dart';
import '../../cubits/stock_home_cubit.dart';
import '../../cubits/stock_movements_cubit.dart';
import '../../repositories/stock_api.dart';
import '../../states/login_state.dart';
import '../../states/stock_home_state.dart';
import '../stock_home.dart';

class StockSession extends StatelessWidget {
  const StockSession({super.key, required this.api, required this.userName});

  final Api api;
  final String userName;

  @override
  Widget build(BuildContext context) {
    final login = context.read<LoginCubit>();

    Future<void> expireSession() async {
      if (login.state is LoginLoaded) await login.signOut(expired: true);
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => StockHomeCubit(api, expireSession)..load()),
        BlocProvider(
          lazy: false,
          create: (_) => StockMovementsCubit(api, expireSession)..load(),
        ),
      ],
      child: BlocListener<StockHomeCubit, StockHomeState>(
        listenWhen: (previous, current) =>
            current is StockHomeLoaded &&
            current.operation?.status == StockOperationStatus.confirmed &&
            (previous is! StockHomeLoaded ||
                previous.operation?.status != StockOperationStatus.confirmed),
        listener: (context, _) => context.read<StockMovementsCubit>().load(),
        child: StockHome(userName: userName),
      ),
    );
  }
}
