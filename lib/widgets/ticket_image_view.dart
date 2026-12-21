import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/parser/ocr_types.dart';

/// Zona pintada sobre la foto.
class OverlayRegion {
  final String id;
  final List<Pt> poly; // normalizado 0..1
  final Color fill;
  final Color stroke;
  final List<String> badges; // p. ej. ["AN×2", "BE"]
  const OverlayRegion({
    required this.id,
    required this.poly,
    required this.fill,
    required this.stroke,
    this.badges = const [],
  });
}

/// Foto del ticket con zonas tocables. Se puede hacer zoom.
class TicketImageView extends StatelessWidget {
  final Uint8List image;
  final int width;
  final int height;
  final List<OverlayRegion> regions;

  /// Zonas tocables (si no se indican, las mismas que se pintan).
  final List<OverlayRegion>? hitRegions;
  final void Function(String id)? onTapRegion;
  final void Function(String id)? onLongPressRegion;
  final void Function(Pt normalized)? onTapPoint;

  const TicketImageView({
    super.key,
    required this.image,
    required this.width,
    required this.height,
    required this.regions,
    this.hitRegions,
    this.onTapRegion,
    this.onLongPressRegion,
    this.onTapPoint,
  });

  String? _hit(Pt p) {
    for (final r in (hitRegions ?? regions).reversed) {
      if (_inside(p, r.poly)) return r.id;
    }
    return null;
  }

  static bool _inside(Pt p, List<Pt> poly) {
    if (poly.length < 3) return false;
    var c = false;
    for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final a = poly[i], b = poly[j];
      if ((a.y > p.y) != (b.y > p.y) &&
          p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) {
        c = !c;
      }
    }
    return c;
  }

  @override
  Widget build(BuildContext context) {
    final aspect = (width > 0 && height > 0) ? width / height : 0.6;
    return InteractiveViewer(
      minScale: 1,
      maxScale: 5,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: LayoutBuilder(builder: (context, box) {
            Pt norm(Offset o) => Pt(o.dx / box.maxWidth, o.dy / box.maxHeight);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final p = norm(d.localPosition);
                onTapPoint?.call(p);
                final id = _hit(p);
                if (id != null) onTapRegion?.call(id);
              },
              onLongPressStart: (d) {
                final id = _hit(norm(d.localPosition));
                if (id != null) onLongPressRegion?.call(id);
              },
              child: Stack(fit: StackFit.expand, children: [
                Image.memory(image, fit: BoxFit.fill, gaplessPlayback: true),
                CustomPaint(painter: _OverlayPainter(regions, Theme.of(context).colorScheme)),
              ]),
            );
          }),
        ),
      ),
    );
  }
}

class _OverlayPainter extends CustomPainter {
  final List<OverlayRegion> regions;
  final ColorScheme scheme;
  _OverlayPainter(this.regions, this.scheme);

  @override
  void paint(Canvas canvas, Size size) {
    for (final r in regions) {
      if (r.poly.length < 3) continue;
      final path = Path()..moveTo(r.poly[0].x * size.width, r.poly[0].y * size.height);
      for (final p in r.poly.skip(1)) {
        path.lineTo(p.x * size.width, p.y * size.height);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = r.fill);
      canvas.drawPath(
        path,
        Paint()
          ..color = r.stroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

      if (r.badges.isEmpty) continue;
      // Etiquetas a la derecha de la fila.
      final tr = r.poly[1], br = r.poly[2];
      final h = (br.y - tr.y).abs() * size.height;
      final fontSize = (h * 0.55).clamp(8.0, 16.0);
      // Se dejan libres los importes (a la derecha).
      var x = tr.x * size.width - size.width * 0.2;
      final cy = (tr.y + br.y) / 2 * size.height;
      for (final label in r.badges.reversed) {
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: scheme.onPrimary,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final w = tp.width + 10, bh = tp.height + 4;
        x -= w;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, cy - bh / 2, w, bh),
          Radius.circular(bh / 2),
        );
        canvas.drawRRect(rect, Paint()..color = scheme.primary);
        tp.paint(canvas, Offset(x + 5, cy - tp.height / 2));
        x -= 4;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OverlayPainter old) => true;
}
