import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../cubits/stock_home_cubit.dart';
import '../../models/stock_item.dart';
import '../../states/stock_home_state.dart';
import 'stock_style.dart';

class StockMovementForm extends StatelessWidget {
  const StockMovementForm({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<StockHomeCubit>();
    return BlocBuilder<StockHomeCubit, StockHomeState>(
      builder: (context, state) {
        final loaded = state is StockHomeLoaded ? state : null;
        final operation = loaded?.operation;
        final canMove = loaded?.canMove ?? false;
        if (operation == null ||
            operation.status == StockOperationStatus.confirmed) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(heightFactor: 1, child: CircularProgressIndicator()),
          );
        }
        final item = operation.item;
        final incoming = operation.incoming;
        final amount = operation.amount;
        final invalid = operation.exceedsBalance;
        final submitting = operation.status == StockOperationStatus.submitting;
        final reasons = operation.reasons;
        final reasonId = operation.reasonId;
        return PopScope(
          canPop: !submitting,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              12,
              24,
              MediaQuery.viewInsetsOf(context).bottom + 40,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                stockSheetHandle(),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Registrar ${incoming ? 'entrada' : 'saída'}',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: submitting
                          ? null
                          : () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: muted),
                    ),
                  ],
                ),
                Text(
                  incoming
                      ? 'Adicione unidades à pastilha selecionada.'
                      : 'Retire unidades da pastilha selecionada.',
                  style: const TextStyle(color: muted),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.code,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Saldo disponível',
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${item.quantity} un.',
                        style: const TextStyle(
                          color: blue,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                DropdownButtonFormField<int>(
                  initialValue: reasonId,
                  decoration: const InputDecoration(
                    labelText: 'Motivo',
                    border: OutlineInputBorder(),
                  ),
                  items: reasons
                      .map(
                        (r) => DropdownMenuItem<int>(
                          value: r.id,
                          child: Text(r.description),
                        ),
                      )
                      .toList(),
                  onChanged: submitting ? null : cubit.reasonChanged,
                ),
                const SizedBox(height: 16),
                Text(
                  'Quantidade de ${incoming ? 'entrada' : 'saída'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  autofocus: false,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  readOnly: submitting,
                  onChanged: cubit.quantityChanged,
                  decoration: InputDecoration(
                    hintText: '0',
                    suffixText: 'un.',
                    errorText: invalid
                        ? 'Saldo insuficiente. Disponível: ${item.quantity} un.\nInforme uma quantidade de até ${item.quantity}.'
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (!invalid) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'O saldo será atualizado após a confirmação.',
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                ],
                if (!canMove && !submitting && operation.message == null)
                  const Text(
                    'Conecte-se ao servidor para movimentar o estoque.',
                  ),
                if (operation.message case final message?)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      message,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 28),
                stockButton(
                  'Confirmar ${incoming ? 'entrada' : 'saída'}${amount > 0 && !invalid ? ' de $amount un.' : ''}',
                  canMove && operation.canSubmit
                      ? () async {
                          final submitted = operation;
                          final confirmed = await cubit.submitMovement();
                          if (!confirmed || !context.mounted) return;
                          Navigator.pop(context, submitted);
                        }
                      : null,
                ),
                const SizedBox(height: 12),
                if (!submitting)
                  stockOutline('Cancelar', () => Navigator.pop(context)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class StockMovementSuccess extends StatelessWidget {
  const StockMovementSuccess({
    super.key,
    required this.item,
    required this.amount,
    required this.incoming,
  });

  final StockItem item;
  final int amount;
  final bool incoming;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            stockSheetHandle(),
            const SizedBox(height: 24),
            const CircleAvatar(
              radius: 36,
              backgroundColor: Color(0xffe8f4ed),
              child: Icon(Icons.check, color: Color(0xff238252)),
            ),
            const SizedBox(height: 24),
            Text(
              incoming ? 'Entrada registrada' : 'Saída registrada',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              '$amount unidades ${incoming ? 'adicionadas à' : 'retiradas da'}\npastilha ${item.name}.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted, fontSize: 16),
            ),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Saldo atualizado',
                    style: TextStyle(color: muted, fontSize: 13),
                  ),
                  Text(
                    '${item.quantity} unidades',
                    style: const TextStyle(
                      color: blue,
                      fontWeight: FontWeight.bold,
                      fontSize: 23,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 36),
            stockButton('Concluir', () => Navigator.pop(context)),
          ],
        ),
      ),
    ),
  );
}
