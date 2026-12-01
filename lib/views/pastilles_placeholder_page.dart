import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:i_stock_mobile/cubits/login_cubit.dart';
import 'package:i_stock_mobile/states/login_state.dart';
import 'package:i_stock_mobile/views/login_page.dart';
import 'package:i_stock_mobile/views/stock_home.dart';
import 'package:i_stock_mobile/repositories/stock_api.dart';

class PastillesPlaceholderPage extends StatelessWidget {
  const PastillesPlaceholderPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.read<LoginCubit>().state;
    if (state is! LoginLoaded) return const LoginPage();
    final baseUrl = dotenv.env['ISTOCK_API_BASE_URL'] ?? '';
    return BlocListener<LoginCubit, LoginState>(
      listenWhen: (previous, current) =>
          previous is LoginLoaded && current is! LoginLoaded,
      listener: (context, state) => Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const LoginPage()),
      ),
      child: StockHome(
        api: Api(
          state.session.accessToken,
          baseUrl.replaceFirst(RegExp(r'/$'), ''),
        ),
        userName: state.email.isEmpty ? 'Usuário' : state.email,
      ),
    );
  }
}
