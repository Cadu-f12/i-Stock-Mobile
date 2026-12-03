import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:i_stock_mobile/cubits/login_cubit.dart';
import 'package:i_stock_mobile/models/stock.dart';
import 'package:i_stock_mobile/repositories/stock_api.dart';

const blue = Color(0xff344895);
const muted = Color(0xff77849b);
const background = Color(0xfff4f5f7);

class StockHome extends StatefulWidget {
  const StockHome({super.key, required this.api, required this.userName});
  final Api api;
  final String userName;
  @override
  State<StockHome> createState() => _StockHomeState();
}

class _StockHomeState extends State<StockHome> {
  final List<StockItem> items = [];
  final List<Movement> movements = [];
  final search = TextEditingController();
  int tab = 0;
  bool loading = true;
  String? loadError;
  @override
  void initState() {
    super.initState();
    load();
    search.addListener(() => setState(() {}));
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final results = await Future.wait<Object>([
        widget.api.pastilles(),
        widget.api.movements(),
      ]);
      if (mounted) {
        setState(() {
          items
            ..clear()
            ..addAll(results[0] as List<StockItem>);
          movements
            ..clear()
            ..addAll(results[1] as List<Movement>);
        });
      }
    } on UnauthorizedException {
      if (mounted) setState(() => loadError = 'Sessão expirada.');
      if (mounted) await context.read<LoginCubit>().signOut(expired: true);
    } catch (_) {
      if (mounted) {
        setState(
          () => loadError = 'Não foi possível carregar. Verifique sua conexão e tente novamente.',
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> movement(StockItem item, bool incoming) async {
    List reasons;
    try {
      reasons = (await widget.api.request('/movement/reasons') as List)
          .where((r) => r['type'] == (incoming ? 'IN' : 'OUT'))
          .toList();
    } on UnauthorizedException {
      if (mounted) await context.read<LoginCubit>().signOut(expired: true);
      return;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível carregar os motivos.'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    if (reasons.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nenhum motivo disponível para esta movimentação.'),
        ),
      );
      return;
    }
    int? reasonId = reasons.length == 1 ? reasons.first['id'] as int : null;
    bool submitting = false;
    final controller = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, update) {
          final amount = int.tryParse(controller.text) ?? 0;
          final invalid = !incoming && amount > item.quantity;
          return Padding(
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
                _handle(),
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
                          : () => Navigator.pop(sheetContext),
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
                          value: r['id'] as int,
                          child: Text(r['description'] ?? ''),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => update(() => reasonId = value),
                ),
                const SizedBox(height: 16),
                Text(
                  'Quantidade de ${incoming ? 'entrada' : 'saída'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  autofocus: false,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => update(() {}),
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
                const SizedBox(height: 28),
                _button(
                  'Confirmar ${incoming ? 'entrada' : 'saída'}${amount > 0 && !invalid ? ' de $amount un.' : ''}',
                  amount > 0 && !invalid && reasonId != null && !submitting
                      ? () async {
                          update(() => submitting = true);
                          try {
                            await widget.api.request(
                              '/movement',
                              body: {
                                'pastille': item.id,
                                'reason_movement_id': reasonId,
                                'quantity': amount,
                              },
                            );
                            if (!sheetContext.mounted) return;
                            Navigator.pop(sheetContext);
                            await load();
                            if (!mounted) return;
                            final updated = items
                                .where((i) => i.id == item.id)
                                .firstOrNull;
                            if (updated != null && loadError == null) {
                              _success(updated, amount, incoming);
                            }
                          } on UnauthorizedException {
                            if (sheetContext.mounted) {
                              Navigator.pop(sheetContext);
                            }
                            if (mounted) {
                              await this.context.read<LoginCubit>().signOut(
                                expired: true,
                              );
                            }
                          } catch (_) {
                            if (sheetContext.mounted) {
                              update(() => submitting = false);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Não foi possível registrar a movimentação. Atualize o saldo e tente novamente.',
                                  ),
                                ),
                              );
                            }
                          }
                        }
                      : null,
                ),
                const SizedBox(height: 12),
                if (!submitting)
                  _outline('Cancelar', () => Navigator.pop(sheetContext)),
              ],
            ),
          );
        },
      ),
    );
  }

  void _success(
    StockItem item,
    int amount,
    bool incoming,
  ) => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 55),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _handle(),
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
          _button('Concluir', () => Navigator.pop(context)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final filtered = movements
        .where(
          (m) => '${m.item.name} ${m.item.code} ${m.author} ${m.reason}'
              .toLowerCase()
              .contains(search.text.toLowerCase()),
        )
        .toList();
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
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                children: [
                  Text(
                    tab == 0 ? 'Pastilhas' : 'Histórico',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tab == 0
                        ? 'Consulte saldos e movimente o estoque.'
                        : 'Todas as movimentações do estoque.',
                    style: const TextStyle(color: muted, fontSize: 14),
                  ),
                  const SizedBox(height: 28),
                  if (loading)
                    const Center(child: CircularProgressIndicator())
                  else if (loadError != null) ...[
                    Center(
                      child: Text(loadError!, textAlign: TextAlign.center),
                    ),
                    const SizedBox(height: 24),
                    _button('Tentar novamente', load),
                  ] else if (tab == 0 && items.isEmpty) ...[
                    const Center(child: Text('Nenhuma pastilha disponível')),
                    const SizedBox(height: 24),
                    _outline('Atualizar lista', load),
                  ] else if (tab == 0)
                    ...items.map(_itemCard)
                  else ...[
                    TextField(
                      controller: search,
                      decoration: InputDecoration(
                        hintText: 'Buscar movimentações',
                        hintStyle: const TextStyle(color: muted, fontSize: 14),
                        prefixIcon: const Icon(Icons.search, color: muted),
                        suffixIcon: search.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: search.clear,
                                icon: const Icon(Icons.close, color: muted),
                              ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xffd4dbe6),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xffd4dbe6),
                          ),
                        ),
                      ),
                    ),
                    if (movements.isEmpty && search.text.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 84),
                        child: Center(
                          child: Text('Nenhuma movimentação registrada.'),
                        ),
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
                      ...filtered.map(_movementCard),
                    ],
                  ],
                ],
              ),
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

  Widget _itemCard(StockItem item) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xffe9ebef)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.code,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${item.quantity}',
                  style: const TextStyle(
                    color: blue,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'unidades',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        const Text('Saldo atual', style: TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _button('＋  Entrada', () => movement(item, true))),
            const SizedBox(width: 12),
            Expanded(child: _outline('−  Saída', () => movement(item, false))),
          ],
        ),
      ],
    ),
  );
  Widget _movementCard(Movement m) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: m.amount > 0
                  ? const Color(0xffe8f4ed)
                  : const Color(0xffe9edfb),
              child: Icon(
                m.amount > 0 ? Icons.arrow_downward : Icons.arrow_upward,
                size: 18,
                color: m.amount > 0 ? Colors.green.shade700 : blue,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.item.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    m.item.code,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${m.amount > 0 ? '+' : '−'}${m.amount.abs()}',
                  style: TextStyle(
                    color: m.amount > 0 ? Colors.green.shade700 : blue,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'unidades',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        const Divider(height: 28),
        Row(
          children: [
            Text(
              m.amount > 0 ? 'Entrada' : 'Saída',
              style: TextStyle(
                color: m.amount > 0 ? Colors.green.shade700 : blue,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                '${m.date.day.toString().padLeft(2, '0')}/${m.date.month.toString().padLeft(2, '0')}/${m.date.year} ${m.date.hour.toString().padLeft(2, '0')}:${m.date.minute.toString().padLeft(2, '0')}  ·  ${m.author}',
                textAlign: TextAlign.end,
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ),
          ],
        ),
        if (m.reason.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              m.reason,
              style: const TextStyle(color: muted, fontSize: 12),
            ),
          ),
      ],
    ),
  );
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
        SizedBox(width: 236, child: _outline('Limpar busca', search.clear)),
      ],
    ),
  );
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

Widget _handle() => Center(
  child: Container(
    width: 48,
    height: 4,
    decoration: BoxDecoration(
      color: const Color(0xffd9dde6),
      borderRadius: BorderRadius.circular(4),
    ),
  ),
);
Widget _button(String label, VoidCallback? action) => SizedBox(
  width: double.infinity,
  height: 48,
  child: FilledButton(
    onPressed: action,
    style: FilledButton.styleFrom(
      backgroundColor: blue,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: Text(label, textAlign: TextAlign.center),
  ),
);
Widget _outline(String label, VoidCallback action) => SizedBox(
  width: double.infinity,
  height: 48,
  child: OutlinedButton(
    onPressed: action,
    style: OutlinedButton.styleFrom(
      foregroundColor: blue,
      side: const BorderSide(color: Color(0xffd4dbe6)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: Text(label),
  ),
);
