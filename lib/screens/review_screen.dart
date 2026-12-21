import 'package:flutter/material.dart';

import '../core/parser/ocr_types.dart';
import '../core/parser/ticket_parser.dart';
import '../core/split.dart';
import '../models/ticket.dart';
import '../services/ids.dart';
import '../services/image_prep.dart';
import '../widgets/line_edit_dialog.dart';
import '../widgets/ticket_image_view.dart';
import 'participants_screen.dart';

enum _HintStep { none, qty, amount }

/// Revisión de lo leído: el que paga comprueba que cuadra y corrige si hace falta.
class ReviewScreen extends StatefulWidget {
  final PreparedImage image;
  final OcrResult ocr;
  final ParsedTicket parsed;
  const ReviewScreen({super.key, required this.image, required this.ocr, required this.parsed});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late List<TicketLine> _lines;
  int? _total;
  _HintStep _hintStep = _HintStep.none;
  Pt? _hintQty;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _load(widget.parsed);
  }

  void _load(ParsedTicket p) {
    _lines = [
      for (final it in p.items)
        TicketLine(id: newId(), qty: it.qty, amountCents: it.amountCents, text: it.text, poly: it.poly),
    ];
    _total = p.totalCents ?? _total;
  }

  int get _sum => _lines.fold(0, (a, b) => a + b.amountCents);

  // ---- columnas indicadas a mano
  OcrWord? _wordAt(Pt n) {
    final px = Pt(n.x * widget.ocr.width, n.y * widget.ocr.height);
    OcrWord? best;
    var bestD = double.infinity;
    for (final w in widget.ocr.words) {
      final c = w.center;
      final d = (c.x - px.x) * (c.x - px.x) + (c.y - px.y) * (c.y - px.y);
      if (d < bestD) {
        bestD = d;
        best = w;
      }
    }
    return best;
  }

  void _onTapPoint(Pt n) {
    if (_hintStep == _HintStep.none) return;
    final w = _wordAt(n);
    if (w == null) return;
    if (_hintStep == _HintStep.qty) {
      setState(() {
        _hintQty = w.center;
        _hintStep = _HintStep.amount;
      });
    } else {
      final parsed = parseTicket(widget.ocr, hint: ColumnHint(qty: _hintQty!, amount: w.center));
      setState(() {
        _load(parsed);
        _hintStep = _HintStep.none;
      });
    }
  }

  List<OverlayRegion> _regions(ColorScheme s) {
    if (_hintStep != _HintStep.none) {
      return [
        for (final w in widget.ocr.words)
          if (parsePriceCents(w.text) != null || RegExp(r'^\d{1,3}$').hasMatch(w.text.trim()))
            OverlayRegion(
              id: w.hashCode.toString(),
              poly: w.corners.map((p) => Pt(p.x / widget.ocr.width, p.y / widget.ocr.height)).toList(),
              fill: s.tertiary.withValues(alpha: 0.25),
              stroke: s.tertiary,
            ),
      ];
    }
    return [
      for (final l in _lines)
        if (l.id == _selected)
          OverlayRegion(
            id: l.id,
            poly: l.poly,
            fill: s.primary.withValues(alpha: 0.18),
            stroke: Colors.transparent,
          ),
    ];
  }

  Future<void> _edit(TicketLine? line) async {
    final res = await showLineEditDialog(context, line);
    if (res == null) return;
    setState(() {
      if (res.delete) {
        _lines.removeWhere((l) => l.id == line?.id);
      } else if (line == null) {
        _lines.add(TicketLine(id: newId(), qty: res.qty, amountCents: res.amountCents, text: res.text));
      } else {
        line
          ..qty = res.qty
          ..amountCents = res.amountCents
          ..text = res.text;
      }
    });
  }

  Future<void> _editTotal() async {
    final c = TextEditingController(text: _total == null ? '' : formatCents(_total!).replaceAll(' €', ''));
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Total del ticket'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: '€'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, parseUserAmount(c.text)),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (v != null) setState(() => _total = v);
  }

  void _continue() {
    final t = Ticket(
      lines: _lines,
      totalCents: _total,
      imageWidth: widget.image.width,
      imageHeight: widget.image.height,
    );
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ParticipantsScreen(ticket: t, image: widget.image.jpeg),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final ok = _total != null && _total == _sum;
    final hintText = switch (_hintStep) {
      _HintStep.qty => 'Toca una CANTIDAD de cualquier fila',
      _HintStep.amount => 'Ahora toca el IMPORTE de esa misma fila',
      _HintStep.none => null,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Revisa el ticket'),
        actions: [
          TextButton(
            onPressed: () => setState(() =>
                _hintStep = _hintStep == _HintStep.none ? _HintStep.qty : _HintStep.none),
            child: Text(_hintStep == _HintStep.none ? 'Indicar columnas' : 'Cancelar'),
          ),
        ],
      ),
      body: Column(children: [
        Material(
          color: hintText != null
              ? s.tertiaryContainer
              : ok
                  ? s.primaryContainer
                  : s.errorContainer,
          child: InkWell(
            onTap: hintText == null ? _editTotal : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(children: [
                Icon(hintText != null
                    ? Icons.touch_app_outlined
                    : ok
                        ? Icons.check_circle_outline
                        : Icons.warning_amber_rounded),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    hintText ??
                        (ok
                            ? 'Cuadra: ${formatCents(_sum)}'
                            : 'Suma ${formatCents(_sum)} · Total ${_total == null ? '¿?' : formatCents(_total!)} — revisa las líneas o toca para cambiar el total'),
                  ),
                ),
              ]),
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: TicketImageView(
            image: widget.image.jpeg,
            width: widget.image.width,
            height: widget.image.height,
            regions: _regions(s),
            hitRegions: [
              for (final l in _lines)
                OverlayRegion(id: l.id, poly: l.poly, fill: Colors.transparent, stroke: Colors.transparent),
            ],
            onTapPoint: _onTapPoint,
            onTapRegion: (id) {
              if (_hintStep != _HintStep.none) return;
              setState(() => _selected = id);
            },
          ),
        ),
        const Divider(height: 1),
        Expanded(
          flex: 2,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 8),
            children: [
              for (final l in _lines)
                ListTile(
                  dense: true,
                  selected: l.id == _selected,
                  leading: CircleAvatar(radius: 14, child: Text('${l.qty}', style: const TextStyle(fontSize: 12))),
                  title: Text(l.text.isEmpty ? 'Línea' : l.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text(formatCents(l.amountCents)),
                  onTap: () {
                    setState(() => _selected = l.id);
                    _edit(l);
                  },
                ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.add),
                title: const Text('Añadir línea a mano'),
                onTap: () => _edit(null),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: FilledButton(
              onPressed: _lines.isEmpty ? null : _continue,
              child: const Text('Continuar'),
            ),
          ),
        ),
      ]),
    );
  }
}
