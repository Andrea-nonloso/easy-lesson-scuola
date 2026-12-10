import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n.dart';
import '../main.dart' show defaultSeed;
import '../store.dart';

/// "#3B82F6" / "3b82f6" → colore; null se non è un esadecimale a 6 cifre.
Color? parseHex(String s) {
  final t = s.trim().replaceFirst('#', '');
  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(t)) return null;
  return Color(0xFF000000 | int.parse(t, radix: 16));
}

String toHex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Colore della luce visibile per una lunghezza d'onda tra 380 e 750 nm (approssimazione di Dan Bruton).
Color wavelengthColor(double nm) {
  double r = 0, g = 0, b = 0;
  if (nm < 440) {
    r = (440 - nm) / 60;
    b = 1;
  } else if (nm < 490) {
    g = (nm - 440) / 50;
    b = 1;
  } else if (nm < 510) {
    g = 1;
    b = (510 - nm) / 20;
  } else if (nm < 580) {
    r = (nm - 510) / 70;
    g = 1;
  } else if (nm < 645) {
    r = 1;
    g = (645 - nm) / 65;
  } else {
    r = 1;
  }
  // Ai bordi dello spettro l'occhio vede meno: il colore si scurisce.
  final f = nm < 420 ? 0.3 + 0.7 * (nm - 380) / 40 : (nm > 700 ? 0.3 + 0.7 * (750 - nm) / 50 : 1.0);
  int ch(double c) => c <= 0 ? 0 : (255 * math.pow(c * f, 0.8)).round().clamp(0, 255);
  return Color.fromARGB(255, ch(r), ch(g), ch(b));
}

enum _Mode { hex, wheel, wave }

/// Opzioni sviluppatore: si può solo creare il tema, partendo da un colore.
class ThemeEditorPage extends StatefulWidget {
  const ThemeEditorPage({super.key});

  @override
  State<ThemeEditorPage> createState() => _ThemeEditorPageState();
}

class _ThemeEditorPageState extends State<ThemeEditorPage> {
  late Color _color = StoreScope.read(context).seed ?? defaultSeed;
  late final _hex = TextEditingController(text: toHex(_color));
  _Mode _mode = _Mode.hex;
  double _nm = 470;

  void _set(Color c, {bool fromHex = false}) {
    setState(() => _color = c);
    if (!fromHex) _hex.text = toHex(c);
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final light = ColorScheme.fromSeed(seedColor: _color, dynamicSchemeVariant: DynamicSchemeVariant.fidelity);
    final dark = ColorScheme.fromSeed(seedColor: _color, brightness: Brightness.dark, dynamicSchemeVariant: DynamicSchemeVariant.fidelity);
    final changed = _color.toARGB32() != (store.seed ?? defaultSeed).toARGB32();

    Widget dots(ColorScheme s) => Wrap(spacing: 6, children: [
          for (final c in [s.primary, s.primaryContainer, s.secondary, s.secondaryContainer, s.tertiary, s.tertiaryContainer, s.surfaceContainerHigh])
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: theme.colorScheme.outlineVariant)),
            ),
        ]);

    return Scaffold(
      appBar: AppBar(title: Text(tr('Crea un tema', 'Create a theme'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // Anteprima: il colore scelto e le tinte che l'app ne ricava, chiare e scure.
          Card(
            elevation: 0,
            margin: EdgeInsets.zero,
            color: theme.colorScheme.surfaceContainerHigh,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: light.primaryContainer, borderRadius: BorderRadius.circular(14)),
                    child: Text('Aa', style: theme.textTheme.titleLarge?.copyWith(color: light.onPrimaryContainer, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(toHex(_color), style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        dots(light),
                        const SizedBox(height: 6),
                        dots(dark),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<_Mode>(
            segments: [
              ButtonSegment(value: _Mode.hex, label: Text(tr('Hex', 'Hex'))),
              ButtonSegment(value: _Mode.wheel, label: Text(tr('Cerchio', 'Wheel'))),
              ButtonSegment(value: _Mode.wave, label: Text(tr('Onda', 'Wave'))),
            ],
            selected: {_mode},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 16),
          switch (_mode) {
            _Mode.hex => TextField(
                controller: _hex,
                decoration: InputDecoration(
                  labelText: tr('Colore esadecimale', 'Hex color'),
                  hintText: '#3B82F6',
                  border: const OutlineInputBorder(),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(12),
                    child: CircleAvatar(radius: 10, backgroundColor: _color),
                  ),
                  errorText: parseHex(_hex.text) == null ? tr('Scrivi 6 cifre, es. #3B82F6', 'Type 6 digits, e.g. #3B82F6') : null,
                ),
                onChanged: (t) {
                  final c = parseHex(t);
                  c == null ? setState(() {}) : _set(c, fromHex: true);
                },
              ),
            _Mode.wheel => Center(child: _HueWheel(color: _color, onChanged: _set)),
            _Mode.wave => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(colors: [for (var nm = 380.0; nm <= 750; nm += 10) wavelengthColor(nm)]),
                    ),
                  ),
                  Slider(
                    min: 380,
                    max: 750,
                    value: _nm,
                    label: '${_nm.round()} nm',
                    divisions: 370,
                    onChanged: (v) {
                      _nm = v;
                      _set(wavelengthColor(v));
                    },
                  ),
                  Text(tr('Lunghezza d\'onda: ${_nm.round()} nm', 'Wavelength: ${_nm.round()} nm'), textAlign: TextAlign.center),
                ],
              ),
          },
          const SizedBox(height: 24),
          FilledButton(
            onPressed: changed && parseHex(_hex.text) != null ? () => store.setSeed(_color) : null,
            child: Text(tr('Applica', 'Apply')),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: store.seed == null
                ? null
                : () {
                    store.setSeed(null);
                    _set(defaultSeed);
                  },
            child: Text(tr('Torna al colore di Easy Lesson', 'Back to the Easy Lesson color')),
          ),
        ],
      ),
    );
  }
}

/// Cerchio dei colori: l'angolo è la tinta, la distanza dal centro la saturazione.
class _HueWheel extends StatelessWidget {
  const _HueWheel({required this.color, required this.onChanged});

  final Color color;
  final ValueChanged<Color> onChanged;

  static const _size = 260.0;

  void _pick(Offset p) {
    final d = p - const Offset(_size / 2, _size / 2);
    final hue = (math.atan2(d.dy, d.dx) * 180 / math.pi + 360) % 360;
    final sat = (d.distance / (_size / 2)).clamp(0.0, 1.0);
    onChanged(HSVColor.fromAHSV(1, hue, sat, 1).toColor());
  }

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(color);
    final a = hsv.hue * math.pi / 180;
    final r = hsv.saturation * _size / 2;
    return GestureDetector(
      onPanDown: (e) => _pick(e.localPosition),
      onPanUpdate: (e) => _pick(e.localPosition),
      child: SizedBox(
        width: _size,
        height: _size,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(colors: [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h % 360, 1, 1).toColor()]),
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Colors.white, Color(0x00FFFFFF)]),
              ),
            ),
            Positioned(
              left: _size / 2 + r * math.cos(a) - 12,
              top: _size / 2 + r * math.sin(a) - 12,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
