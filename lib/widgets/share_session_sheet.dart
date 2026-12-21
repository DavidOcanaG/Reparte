import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../services/ticket_controller.dart';

const _durations = <(String, Duration?)>[
  ('1 hora', Duration(hours: 1)),
  ('24 horas', Duration(hours: 24)),
  ('7 días', Duration(days: 7)),
  ('Sin límite', null),
];

Future<void> showShareSessionSheet(BuildContext context, TicketController c) async {
  if (!c.isShared) {
    final choice = await showModalBottomSheet<(String, Duration?)>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Cada uno marcará lo suyo desde su móvil, sin instalar nada. ¿Cuánto dura la sesión?'),
          ),
          for (final d in _durations)
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(d.$1),
              onTap: () => Navigator.pop(ctx, d),
            ),
        ]),
      ),
    );
    if (choice == null || !context.mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      await c.share(choice.$2);
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo crear la sesión: $e')));
      }
      return;
    }
    if (!context.mounted) return;
    Navigator.of(context).pop();
  }

  final code = c.sessionCode!;
  final link = sessionLink(code);
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Escanead para entrar', style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 12),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(8),
            child: QrImageView(data: link, size: 200),
          ),
          const SizedBox(height: 12),
          SelectableText('Código: $code', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: link));
                  ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Enlace copiado')));
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copiar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => SharePlus.instance.share(ShareParams(
                  text: 'Marca lo que has tomado en $kAppName: $link',
                )),
                icon: const Icon(Icons.share_outlined),
                label: const Text('Enviar'),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
}
