import 'package:flutter/material.dart';

import '../services/groups_store.dart';
import '../services/ids.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  List<SavedGroup> _groups = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final g = await GroupsStore.load();
    if (mounted) setState(() => _groups = g);
  }

  Future<void> _edit(SavedGroup? g) async {
    final title = TextEditingController(text: g?.title ?? '');
    final names = TextEditingController(text: g?.names.join('\n') ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(g == null ? 'Nuevo grupo' : 'Editar grupo'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'Título')),
          const SizedBox(height: 8),
          TextField(
            controller: names,
            minLines: 4,
            maxLines: 8,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Personas (una por línea)', border: OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(80, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok != true || title.text.trim().isEmpty) return;
    final list = names.text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    await GroupsStore.upsert(SavedGroup(id: g?.id ?? newId(), title: title.text.trim(), names: list));
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Grupos guardados')),
      floatingActionButton: FloatingActionButton(
        elevation: 0,
        onPressed: () => _edit(null),
        child: const Icon(Icons.add),
      ),
      body: _groups.isEmpty
          ? const Center(child: Text('Guarda grupos para cargarlos en un toque'))
          : ListView(children: [
              for (final g in _groups)
                ListTile(
                  title: Text(g.title),
                  subtitle: Text(g.names.join(', '), maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => _edit(g),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await GroupsStore.remove(g.id);
                      await _reload();
                    },
                  ),
                ),
            ]),
    );
  }
}
