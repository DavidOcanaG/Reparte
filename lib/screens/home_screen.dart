import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config.dart';
import '../core/parser/ticket_parser.dart';
import '../services/firebase_boot.dart';
import '../services/image_prep.dart';
import '../services/ocr_service.dart';
import 'groups_screen.dart';
import 'join_screen.dart';
import 'review_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _busy = false;

  Future<void> _scan(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 92,
    );
    if (picked == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final bytes = await picked.readAsBytes();
      // En web el navegador decodifica y recorta la foto (ocr.js); en el móvil la preparamos aquí.
      final prepared = kIsWeb ? PreparedImage(bytes, 0, 0) : await prepareImage(bytes);
      final out = await runOcr(prepared.jpeg, prepared.width, prepared.height);
      final parsed = parseTicket(out.ocr);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ReviewScreen(image: out.image ?? prepared, ocr: out.ocr, parsed: parsed),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo leer el ticket: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text(kAppName),
        actions: [
          if (ocrAvailable)
            IconButton(
              tooltip: 'Grupos guardados',
              icon: const Icon(Icons.groups_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const GroupsScreen()),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _busy
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Leyendo el ticket…'),
                  ]),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    Icon(Icons.receipt_long, size: 72, color: t.colorScheme.primary),
                    const SizedBox(height: 16),
                    Text('Divide la cuenta en segundos',
                        textAlign: TextAlign.center, style: t.textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      ocrAvailable
                          ? 'Haz una foto al ticket y que cada uno marque lo que ha tomado.'
                          : 'Introduce el código de la sesión para marcar lo que has tomado.',
                      textAlign: TextAlign.center,
                      style: t.textTheme.bodyMedium,
                    ),
                    const Spacer(),
                    if (ocrAvailable) ...[
                      FilledButton.icon(
                        onPressed: () => _scan(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: const Text('Escanear ticket'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => _scan(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Elegir de la galería'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (FirebaseBoot.available)
                      TextButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const JoinScreen()),
                        ),
                        icon: const Icon(Icons.login),
                        label: const Text('Unirme con un código'),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
