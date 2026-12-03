import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/login_cubit.dart';
import '../cubits/stock_home_cubit.dart';
import '../states/stock_home_state.dart';
import 'stock_movements.dart';
import 'widgets/stock_item_card.dart';
import 'widgets/stock_movement_form.dart';
import 'widgets/stock_style.dart';

class StockHome extends StatefulWidget {
  const StockHome({super.key, required this.userName});

  final String userName;

  @override
  State<StockHome> createState() => _StockHomeState();
}

class _StockHomeState extends State<StockHome> {
  final stockSearch = TextEditingController();
  int tab = 0;

  @override
  void initState() {
    super.initState();
    stockSearch.text = context.read<StockHomeCubit>().state.query;
  }

  @override
  void dispose() {
    stockSearch.dispose();
    super.dispose();
  }

  Future<void> _movementChanged(
    BuildContext context,
    StockHomeState state,
  ) async {
    if (state is! StockHomeLoaded || state.operation == null) return;
    final cubit = context.read<StockHomeCubit>();
    final operation = state.operation!;
    if (operation.status == StockOperationStatus.error &&
        operation.reasons.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(operation.message!)));
      cubit.cancelMovement();
      return;
    }
    final submitted = await showModalBottomSheet<StockOperation>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const StockMovementForm()),
    );
    if (!context.mounted || cubit.isClosed) return;
    if (submitted == null) {
      cubit.cancelMovement();
      return;
    }
    final result = cubit.state;
    if (result is! StockHomeLoaded || result.fromCache) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Movimentação registrada. Não foi possível atualizar o saldo.',
          ),
        ),
      );
      return;
    }
    final item = result.items
        .where((item) => item.id == submitted.item.id)
        .firstOrNull;
    if (item == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => StockMovementSuccess(
        item: item,
        amount: submitted.amount,
        incoming: submitted.incoming,
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<StockHomeCubit, StockHomeState>(
        listenWhen: (previous, current) =>
            previous is StockHomeLoaded &&
            previous.operation?.status == StockOperationStatus.loadingReasons &&
            current is StockHomeLoaded &&
            (current.operation?.status == StockOperationStatus.editing ||
                current.operation?.status == StockOperationStatus.error),
        listener: _movementChanged,
        builder: _buildContent,
      );

  Widget _buildContent(BuildContext context, StockHomeState state) {
    final cubit = context.read<StockHomeCubit>();
    final loaded = state is StockHomeLoaded ? state : null;
    final items = loaded?.items ?? const [];
    final canMove = loaded?.canMove ?? false;
    final visibleItems = state is StockHomeLoaded
        ? state.visibleItems
        : const [];
    final load = cubit.load;
    final loadStatus = switch (state) {
      StockHomeLoaded() => null,
      StockHomeError(:final message) => Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          stockButton('Tentar novamente', load),
        ],
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'I-STOCK',
                          style: TextStyle(
                            color: blue,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          widget.userName,
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Bloquear',
                    onPressed: () => context.read<LoginCubit>().lock(),
                    icon: const Icon(Icons.lock_outline, color: blue),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      try {
                        await context.read<LoginCubit>().signOut();
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Não foi possível apagar a sessão salva. Tente sair novamente.',
                              ),
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Sair'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: tab == 0
                  ? ListView(
                      key: const ValueKey('pastilles'),
                      padding: const EdgeInsets.all(24),
                      children: [
                        Text(
                          'Pastilhas',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Consulte saldos e movimente o estoque.',
                          style: const TextStyle(color: muted, fontSize: 14),
                        ),
                        const SizedBox(height: 28),
                        if (loaded?.fromCache == true) ...[
                          const Text('Sem conexão. Exibindo pastilhas salvas.'),
                          stockOutline('Tentar atualizar', load),
                          const SizedBox(height: 16),
                        ] else if (loaded != null && !canMove) ...[
                          const Text(
                            'Conecte-se ao servidor para movimentar o estoque.',
                          ),
                          stockOutline('Tentar atualizar', load),
                          const SizedBox(height: 16),
                        ] else if (loaded?.cacheWriteFailed == true) ...[
                          const Text(
                            'Pastilhas atualizadas, mas não foi possível salvá-las para consulta offline.',
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (loadStatus != null)
                          loadStatus
                        else if (items.isEmpty) ...[
                          const Center(
                            child: Text('Nenhuma pastilha disponível'),
                          ),
                          const SizedBox(height: 24),
                          stockOutline('Atualizar lista', load),
                        ] else ...[
                          TextField(
                            key: const ValueKey('stock-search'),
                            controller: stockSearch,
                            decoration: const InputDecoration(
                              labelText: 'Buscar pastilhas',
                              prefixIcon: Icon(Icons.search),
                            ),
                            onChanged: cubit.search,
                          ),
                          const SizedBox(height: 16),
                          if (visibleItems.isEmpty)
                            const Center(
                              child: Text('Nenhuma pastilha encontrada'),
                            )
                          else
                            ...visibleItems.map(
                              (item) => StockItemCard(
                                item: item,
                                onEntry: canMove
                                    ? () => cubit.prepareMovement(item, true)
                                    : null,
                                onWithdrawal: canMove
                                    ? () => cubit.prepareMovement(item, false)
                                    : null,
                              ),
                            ),
                        ],
                      ],
                    )
                  : const StockMovements(),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Row(
                children: [
                  Expanded(
                    child: _nav(Icons.inventory_2_outlined, 'Pastilhas', 0),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: _nav(Icons.access_time, 'Histórico', 1)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nav(IconData icon, String label, int index) => InkWell(
    onTap: () => setState(() => tab = index),
    child: Container(
      height: 48,
      decoration: BoxDecoration(
        color: tab == index ? const Color(0xffe9edfb) : Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: tab == index ? blue : muted),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: tab == index ? blue : muted,
              fontWeight: tab == index ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    ),
  );
}
