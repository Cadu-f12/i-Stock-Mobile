import 'package:flutter/material.dart';

import '../../models/stock_item.dart';
import 'stock_style.dart';

class StockItemCard extends StatelessWidget {
  const StockItemCard({
    super.key,
    required this.item,
    required this.onEntry,
    required this.onWithdrawal,
  });

  final StockItem item;
  final VoidCallback? onEntry;
  final VoidCallback? onWithdrawal;

  @override
  Widget build(BuildContext context) => Container(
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
            Expanded(child: stockButton('＋  Entrada', onEntry)),
            const SizedBox(width: 12),
            Expanded(child: stockOutline('−  Saída', onWithdrawal)),
          ],
        ),
      ],
    ),
  );
}
