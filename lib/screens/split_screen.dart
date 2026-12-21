import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/split.dart';
import '../models/ticket.dart';
import '../services/firebase_boot.dart';
import '../services/ids.dart';
import '../services/ticket_controller.dart';
import '../widgets/person_colors.dart';
import '../widgets/share_session_sheet.dart';
import '../widgets/summary_sheet.dart';
import '../widgets/ticket_image_view.dart';

class SplitScreen extends StatefulWidget {
  final TicketController controller;
  const SplitScreen({super.key, required this.controller});

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  TicketController get c => widget.controller;
  bool _listMode = false;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _listMode = c.image == null;
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  List<String> _badges(TicketLine l) {
    final out = <String>[];
    for (final e in (c.ticket.claims[l.id] ?? const <String, int>{}).entries) {
      final p = c.ticket.personById(e.key);
      if (p == null || e.value <= 0) continue;
      out.add(e.value > 1 ? '${p.initials}×${e.value}' : p.initials);
    }
    return out;
  }

  int _claimed(TicketLine l) =>
      (c.ticket.claims[l.id] ?? const <String, int>{}).values.fold(0, (a, b) => a + b);

  (Color, Color) _colors(TicketLine l, ColorScheme s) {
    final mine = c.meId != null && c.ticket.unitsOf(l.id, c.meId!) > 0;
    final claimed = _claimed(l);
    if (mine) return (s.primary.withValues(alpha: 0.30), s.primary);
    if (claimed >= l.qty) return (s.secondary.withValues(alpha: 0.18), s.secondary);
    if (claimed > 0) return (Colors.amber.withValues(alpha: 0.22), Colors.amber.shade700);
    return (Colors.amber.withValues(alpha: 0.08), Colors.amber.shade700.withValues(alpha: 0.6));
  }

  void _needMe() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Primero elige quién eres arriba')),
    );
  }

  Future<void> _tap(TicketLine l) async {
    if (c.meId == null) return _needMe();
    HapticFeedback.selectionClick();
    await c.tapLine(l);
  }

  OverlayRegion? _region(TicketLine l) {
    if (l.poly.isEmpty) return null;
    final t = c.ticket;
    if (_showAll) {
      final claims = (t.claims[l.id] ?? const <String, int>{}).entries.where((e) => e.value > 0).toList();
      if (claims.isEmpty) return null;
      return OverlayRegion(
        id: l.id,
        poly: l.poly,
        fill: Colors.transparent,
        stroke: Colors.transparent,
        segments: [for (final e in claims) (personColor(t, e.key), e.value)],
        leftLabels: [
          for (final e in claims) (personColor(t, e.key), l.qty > 1 ? '${e.value}' : ''),
        ],
      );
    }
    final me = c.meId;
    if (me == null) return null;
    final units = t.unitsOf(l.id, me);
    if (units == 0) return null;
    final color = personColor(t, me);
    return OverlayRegion(
      id: l.id,
      poly: l.poly,
      fill: color.withValues(alpha: 0.28),
      stroke: Colors.transparent,
      leftLabels: l.qty > 1 ? [(color, '$units')] : const [],
    );
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reiniciar'),
        content: const Text('Se borrará todo lo que se ha marcado, de todas las personas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reiniciar'),
          ),
        ],
      ),
    );
    if (ok == true) await c.clearAll();
  }

  Future<void> _addMe() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cómo te llamas?'),
        content: TextField(controller: ctrl, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Añadirme'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final p = Participant(id: newId(), name: name);
    await c.addPerson(p);
    c.setMe(p.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = Theme.of(context).colorScheme;
        final t = c.ticket;
        final split = c.split;
        final payer = t.personById(t.payerId);
        final me = c.me;

        if (c.sessionEnded && !c.isOwner) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Esta sesión ha terminado o ha caducado.')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(c.isShared ? 'Sesión ${c.sessionCode}' : 'Repartir'),
            actions: [
              IconButton(
                tooltip: _showAll ? 'Ver solo lo mío' : 'Ver lo de todos',
                isSelected: _showAll,
                onPressed: () => setState(() => _showAll = !_showAll),
                icon: const Icon(Icons.groups_outlined),
                selectedIcon: const Icon(Icons.groups),
              ),
              IconButton(
                tooltip: _listMode ? 'Ver ticket' : 'Ver lista',
                onPressed: c.image == null ? null : () => setState(() => _listMode = !_listMode),
                icon: Icon(_listMode ? Icons.receipt_long_outlined : Icons.view_list_outlined),
              ),
              if (c.isOwner && FirebaseBoot.available && c.image != null)
                IconButton(
                  tooltip: 'Compartir sesión',
                  icon: Icon(c.isShared ? Icons.qr_code_2 : Icons.ios_share),
                  onPressed: () => showShareSessionSheet(context, c),
                ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'reset') _reset();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'reset', child: Text('Reiniciar selecciones')),
                ],
              ),
            ],
          ),
          body: Column(children: [
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                children: [
                  Center(child: Text('Soy:', style: Theme.of(context).textTheme.labelLarge)),
                  const SizedBox(width: 8),
                  for (final p in t.people)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: personColor(t, p.id), radius: 7),
                        label: Text(p.name),
                        selected: p.id == c.meId,
                        onSelected: (_) => c.setMe(p.id),
                      ),
                    ),
                  if (c.isShared && !c.isOwner)
                    ActionChip(
                      avatar: const Icon(Icons.person_add_alt, size: 18),
                      label: const Text('No estoy'),
                      onPressed: _addMe,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(
                me == null
                    ? 'Elige quién eres y toca lo que has tomado.'
                    : 'Toca tus líneas (una vez por unidad). Mantén pulsado para quitar.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: _listMode || c.image == null
                  ? ListView(children: [
                      for (final l in t.lines)
                        ListTile(
                          tileColor: _colors(l, s).$1,
                          onTap: () => _tap(l),
                          onLongPress: () => c.clearLine(l),
                          leading: CircleAvatar(radius: 14, child: Text('${l.qty}', style: const TextStyle(fontSize: 12))),
                          title: Text(l.text.isEmpty ? 'Línea' : l.text),
                          subtitle: _badges(l).isEmpty
                              ? null
                              : Wrap(spacing: 6, children: [
                                  for (final e in (t.claims[l.id] ?? const <String, int>{}).entries)
                                    if (e.value > 0 && t.personById(e.key) != null)
                                      Text(
                                        e.value > 1 ? '${t.personById(e.key)!.name} ×${e.value}' : t.personById(e.key)!.name,
                                        style: TextStyle(color: personColor(t, e.key), fontWeight: FontWeight.w600),
                                      ),
                                ]),
                          trailing: Text(formatCents(l.amountCents)),
                        ),
                    ])
                  : TicketImageView(
                      image: c.image!,
                      width: t.imageWidth,
                      height: t.imageHeight,
                      // Nada encima del ticket salvo tus líneas (o las de todos en la vista general).
                      regions: [
                        for (final l in t.lines)
                          if (_region(l) case final r?) r,
                      ],
                      hitRegions: [
                        for (final l in t.lines)
                          if (l.poly.isNotEmpty) OverlayRegion(id: l.id, poly: l.poly, fill: Colors.transparent, stroke: Colors.transparent),
                      ],
                      onTapRegion: (id) {
                        final l = t.lines.where((x) => x.id == id).firstOrNull;
                        if (l != null) _tap(l);
                      },
                      onLongPressRegion: (id) {
                        final l = t.lines.where((x) => x.id == id).firstOrNull;
                        if (l != null) c.clearLine(l);
                      },
                    ),
            ),
            if (!_listMode && t.lines.any((l) => l.poly.isEmpty))
              TextButton(
                onPressed: () => setState(() => _listMode = true),
                child: const Text('Hay líneas añadidas a mano: ver lista'),
              ),
            Material(
              color: s.surfaceContainerHigh,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(
                          me == null ? 'Total ${formatCents(t.linesSumCents)}' : 'Lo tuyo: ${formatCents(split.shares[me.id] ?? 0)}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (me != null && payer != null && me.id != payer.id)
                          Text('Le debes a ${payer.name}: ${formatCents(split.owes[me.id] ?? 0)}'),
                        if (split.unassignedCents > 0)
                          Text('Sin marcar: ${formatCents(split.unassignedCents)}',
                              style: TextStyle(color: Colors.amber.shade800)),
                      ]),
                    ),
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(minimumSize: const Size(110, 48)),
                      onPressed: () => showSummarySheet(context, c),
                      child: const Text('Resumen'),
                    ),
                  ]),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}
