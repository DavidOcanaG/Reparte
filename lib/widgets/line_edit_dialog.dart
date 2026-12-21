import 'package:flutter/material.dart';

import '../core/split.dart';
import '../models/ticket.dart';

class LineEditResult {
  final int qty;
  final int amountCents;
  final String text;
  final bool delete;
  const LineEditResult(this.qty, this.amountCents, this.text, {this.delete = false});
}

Future<LineEditResult?> showLineEditDialog(BuildContext context, TicketLine? line) {
  final qty = TextEditingController(text: '${line?.qty ?? 1}');
  final amount = TextEditingController(
    text: line == null ? '' : formatCents(line.amountCents).replaceAll(' €', ''),
  );
  final text = TextEditingController(text: line?.text ?? '');
  return showDialog<LineEditResult>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(line == null ? 'Nueva línea' : 'Editar línea'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: text, decoration: const InputDecoration(labelText: 'Descripción (opcional)')),
        Row(children: [
          SizedBox(
            width: 80,
            child: TextField(
              controller: qty,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Cant.'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Importe total de la línea', suffixText: '€'),
            ),
          ),
        ]),
      ]),
      actions: [
        if (line != null)
          TextButton(
            onPressed: () => Navigator.pop(ctx, const LineEditResult(0, 0, '', delete: true)),
            child: const Text('Eliminar'),
          ),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
          onPressed: () {
            final q = int.tryParse(qty.text.trim()) ?? 1;
            final a = parseUserAmount(amount.text);
            if (a == null) return;
            Navigator.pop(ctx, LineEditResult(q < 1 ? 1 : q, a, text.text.trim()));
          },
          child: const Text('Guardar'),
        ),
      ],
    ),
  );
}
