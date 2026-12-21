import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/split.dart';
import '../services/ticket_controller.dart';

String summaryText(TicketController c) {
  final t = c.ticket;
  final s = c.split;
  final payer = t.personById(t.payerId);
  final b = StringBuffer('🧾 Cuenta: ${formatCents(t.linesSumCents)}');
  if (payer != null) b.write(' · pagó ${payer.name}');
  b.writeln();
  for (final p in t.people) {
    final share = s.shares[p.id] ?? 0;
    if (p.id == payer?.id) {
      b.writeln('• ${p.name}: ${formatCents(share)} (pagó)');
    } else {
      b.writeln('• ${p.name} → ${payer?.name ?? 'quien pagó'}: ${formatCents(share)}');
    }
  }
  if (s.unassignedCents > 0) b.writeln('Sin marcar: ${formatCents(s.unassignedCents)}');
  return b.toString().trim();
}

Future<void> showSummarySheet(BuildContext context, TicketController c) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (ctx, _) {
        final t = c.ticket;
        final s = c.split;
        final payer = t.personById(t.payerId);
        final theme = Theme.of(ctx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Resumen', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Total ${formatCents(t.linesSumCents)}${payer != null ? ' · pagó ${payer.name}' : ''}'),
              if (t.totalCents != null && t.totalCents != t.linesSumCents)
                Text('Ojo: el total del ticket es ${formatCents(t.totalCents!)}',
                    style: TextStyle(color: theme.colorScheme.error)),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final p in t.people)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(child: Text(p.initials)),
                      title: Text(p.name),
                      subtitle: Text(p.id == payer?.id
                          ? 'Ha pagado · lo suyo ${formatCents(s.shares[p.id] ?? 0)}'
                          : 'Debe a ${payer?.name ?? 'quien pagó'}'),
                      trailing: Text(
                        formatCents(s.shares[p.id] ?? 0),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  if (s.unassignedCents > 0)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(child: Icon(Icons.help_outline)),
                      title: const Text('Sin marcar'),
                      trailing: Text(formatCents(s.unassignedCents),
                          style: theme.textTheme.titleMedium?.copyWith(color: Colors.amber.shade800)),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => SharePlus.instance.share(ShareParams(text: summaryText(c))),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Enviar resumen'),
              ),
            ]),
          ),
        );
      },
    ),
  );
}
