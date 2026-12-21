import 'package:flutter/material.dart';

import '../services/firebase_boot.dart';
import '../services/session_service.dart';
import '../services/ticket_controller.dart';
import 'split_screen.dart';

/// Entrar a una sesión compartida (app o web de invitados).
class JoinScreen extends StatefulWidget {
  final String? initialCode;
  const JoinScreen({super.key, this.initialCode});

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  late final _code = TextEditingController(text: widget.initialCode ?? '');
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if ((widget.initialCode ?? '').isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _join());
    }
  }

  Future<void> _join() async {
    final code = _code.text.trim().toUpperCase();
    if (code.length < 4) return;
    if (!FirebaseBoot.available) {
      setState(() => _error = 'Las sesiones no están disponibles ahora mismo.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final t = await SessionService.fetch(code);
      if (t == null) {
        setState(() => _error = 'No existe ninguna sesión con ese código (o ha caducado).');
        return;
      }
      final img = await SessionService.image(code);
      final ctrl = TicketController(ticket: t, image: img, isOwner: false)..attach(code);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => SplitScreen(controller: ctrl)),
      );
    } catch (e) {
      setState(() => _error = 'No se pudo entrar: la sesión no existe o ha caducado.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Unirme a una sesión')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
                decoration: const InputDecoration(labelText: 'Código', border: OutlineInputBorder()),
                onSubmitted: (_) => _join(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _join,
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Entrar'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
