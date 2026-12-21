import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/ticket.dart';
import '../services/groups_store.dart';
import '../services/ids.dart';
import '../services/ticket_controller.dart';
import 'split_screen.dart';

class ParticipantsScreen extends StatefulWidget {
  final Ticket ticket;
  final Uint8List image;
  const ParticipantsScreen({super.key, required this.ticket, required this.image});

  @override
  State<ParticipantsScreen> createState() => _ParticipantsScreenState();
}

class _ParticipantsScreenState extends State<ParticipantsScreen> {
  final _name = TextEditingController();
  final _focus = FocusNode();
  List<Participant> get _people => widget.ticket.people;

  void _add() {
    final n = _name.text.trim();
    if (n.isEmpty) return;
    setState(() {
      _people.add(Participant(id: newId(), name: n));
      widget.ticket.payerId ??= _people.first.id;
    });
    _name.clear();
    _focus.requestFocus();
  }

  Future<void> _loadGroup() async {
    final groups = await GroupsStore.load();
    if (!mounted) return;
    if (groups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aún no tienes grupos guardados')),
      );
      return;
    }
    final g = await showModalBottomSheet<SavedGroup>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          for (final g in groups)
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: Text(g.title),
              subtitle: Text(g.names.join(', '), maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => Navigator.pop(ctx, g),
            ),
        ]),
      ),
    );
    if (g == null) return;
    setState(() {
      final existing = _people.map((p) => p.name.toLowerCase()).toSet();
      for (final n in g.names) {
        if (!existing.contains(n.toLowerCase())) _people.add(Participant(id: newId(), name: n));
      }
      widget.ticket.payerId ??= _people.isEmpty ? null : _people.first.id;
    });
  }

  Future<void> _saveGroup() async {
    final c = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Guardar grupo'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nombre del grupo', hintText: 'Amigos del fútbol'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (title == null || title.isEmpty) return;
    await GroupsStore.upsert(SavedGroup(id: newId(), title: title, names: _people.map((p) => p.name).toList()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Grupo "$title" guardado')));
    }
  }

  void _go() {
    final controller = TicketController(
      ticket: widget.ticket,
      image: widget.image,
      isOwner: true,
      meId: widget.ticket.payerId,
    );
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SplitScreen(controller: controller)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('¿Quiénes sois?'),
        actions: [
          IconButton(
            tooltip: 'Cargar grupo',
            onPressed: _loadGroup,
            icon: const Icon(Icons.group_add_outlined),
          ),
          if (_people.length > 1)
            IconButton(
              tooltip: 'Guardar como grupo',
              onPressed: _saveGroup,
              icon: const Icon(Icons.bookmark_add_outlined),
            ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _name,
                focusNode: _focus,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(onPressed: _add, icon: const Icon(Icons.add)),
          ]),
        ),
        if (_people.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Marca quién ha pagado la cuenta'),
            ),
          ),
        Expanded(
          child: RadioGroup<String>(
            groupValue: widget.ticket.payerId,
            onChanged: (v) => setState(() => widget.ticket.payerId = v),
            child: ListView(children: [
              for (final p in _people)
                ListTile(
                  leading: Radio<String>(value: p.id),
                  title: Text(p.name),
                  subtitle: p.id == widget.ticket.payerId ? const Text('Ha pagado') : null,
                  onTap: () => setState(() => widget.ticket.payerId = p.id),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _people.remove(p);
                      if (widget.ticket.payerId == p.id) {
                        widget.ticket.payerId = _people.isEmpty ? null : _people.first.id;
                      }
                    }),
                  ),
                ),
            ]),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: FilledButton(
              onPressed: _people.length < 2 || widget.ticket.payerId == null ? null : _go,
              child: const Text('Repartir'),
            ),
          ),
        ),
      ]),
    );
  }
}
