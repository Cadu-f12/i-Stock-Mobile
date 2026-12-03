import 'package:flutter/material.dart';

import '../../models/movements.dart';
import 'stock_style.dart';

class StockMovementCard extends StatelessWidget {
  const StockMovementCard({super.key, required this.movement});

  final Movement movement;

  @override
  Widget build(BuildContext context) {
    final m = movement;
    return Container(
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
  }
}
