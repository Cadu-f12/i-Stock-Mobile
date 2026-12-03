import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubits/stock_movements_cubit.dart';
import '../states/stock_movements_state.dart';
import 'widgets/stock_movement_card.dart';
import 'widgets/stock_style.dart';

class StockMovements extends StatefulWidget {
  const StockMovements({super.key});

  @override
  State<StockMovements> createState() => _StockMovementsState();
}

class _StockMovementsState extends State<StockMovements> {
  final search = TextEditingController();

  @override
  void initState() {
    super.initState();
    search.text = context.read<StockMovementsCubit>().state.query;
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void _clearSearch() {
    search.clear();
    context.read<StockMovementsCubit>().search('');
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<StockMovementsCubit, StockMovementsState>(
        builder: _buildContent,
      );

  Widget _buildContent(BuildContext context, StockMovementsState state) {
    final cubit = context.read<StockMovementsCubit>();
    final movements = state is StockMovementsLoaded
        ? state.movements
        : const [];
    final filtered = state is StockMovementsLoaded
        ? state.visibleMovements
        : const [];
    final loadStatus = switch (state) {
      StockMovementsLoaded() => null,
      StockMovementsError(:final message) => Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          stockButton('Tentar novamente', cubit.load),
        ],
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Histórico',
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Todas as movimentações do estoque.',
          style: const TextStyle(color: muted, fontSize: 14),
        ),
        const SizedBox(height: 28),
        if (state is StockMovementsLoaded && state.fromCache) ...[
          const Text('Sem conexão. Exibindo movimentações salvas.'),
          stockOutline('Tentar atualizar', cubit.load),
          const SizedBox(height: 16),
        ] else if (state is StockMovementsLoaded && state.cacheWriteFailed) ...[
          const Text(
            'Histórico atualizado, mas não foi possível salvá-lo para consulta offline.',
          ),
          const SizedBox(height: 16),
        ],
        if (loadStatus case final status?)
          status
        else ...[
          TextField(
            controller: search,
            onChanged: cubit.search,
            decoration: InputDecoration(
              hintText: 'Buscar movimentações',
              hintStyle: const TextStyle(color: muted, fontSize: 14),
              prefixIcon: const Icon(Icons.search, color: muted),
              suffixIcon: state.query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: _clearSearch,
                      icon: const Icon(Icons.close, color: muted),
                    ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xffd4dbe6)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xffd4dbe6)),
              ),
            ),
          ),
          if (movements.isEmpty && state.query.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 84),
              child: Center(child: Text('Nenhuma movimentação registrada.')),
            )
          else if (filtered.isEmpty)
            _empty()
          else ...[
            const SizedBox(height: 28),
            const Text(
              'MOVIMENTAÇÕES RECENTES',
              style: TextStyle(
                color: muted,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            ...filtered.map(
              (movement) => StockMovementCard(movement: movement),
            ),
          ],
        ],
      ],
    );
  }

  Widget _empty() => Padding(
    padding: const EdgeInsets.only(top: 84),
    child: Column(
      children: [
        const CircleAvatar(
          radius: 32,
          backgroundColor: Color(0xffe9edfb),
          child: Icon(Icons.search, color: blue),
        ),
        const SizedBox(height: 24),
        const Text(
          'Nenhuma movimentação',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        Text(
          'Não encontramos resultados para “${search.text}”.\nTente outro termo ou limpe a busca.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted),
        ),
        const SizedBox(height: 36),
        SizedBox(
          width: 236,
          child: OutlinedButton(
            onPressed: _clearSearch,
            child: const Text('Limpar busca'),
          ),
        ),
      ],
    ),
  );
}
