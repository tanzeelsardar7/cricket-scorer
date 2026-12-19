import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'store.dart';

void go(BuildContext c, Widget p) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => p));

OverlayEntry? _toast;
Timer? _toastTimer;

/// Small floating message without any background box or slide animation.
void snack(BuildContext c, String m) {
  try {
    _toastTimer?.cancel();
    _toast?.remove();
    final cs = Theme.of(c).colorScheme;
    final entry = OverlayEntry(
      builder: (ctx) => Positioned(
        left: 24,
        right: 24,
        bottom: MediaQuery.of(ctx).viewPadding.bottom + 96,
        child: IgnorePointer(child: _ToastText(m, cs.onSurface, cs.surface)),
      ),
    );
    _toast = entry;
    Overlay.of(c, rootOverlay: true).insert(entry);
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      entry.remove();
      if (_toast == entry) _toast = null;
    });
  } catch (_) {}
}

class _ToastText extends StatelessWidget {
  final String text;
  final Color fg, glow;
  const _ToastText(this.text, this.fg, this.glow);
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 180),
        builder: (_, v, child) => Opacity(opacity: v, child: child),
        child: Material(
          type: MaterialType.transparency,
          child: Center(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: fg,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                shadows: [
                  Shadow(color: glow, blurRadius: 4),
                  Shadow(color: glow, blurRadius: 8),
                  Shadow(color: glow, blurRadius: 14),
                ],
              ),
            ),
          ),
        ),
      );
}

Future<bool> confirm(BuildContext c, String title, String msg, {String ok = 'Yes'}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

Widget cell(String t, {double w = 36, bool bold = false, double size = 13}) => SizedBox(
      width: w,
      child: Text(t,
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontSize: size)),
    );

class ThemeButton extends StatelessWidget {
  const ThemeButton({super.key});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: 'Light / dark',
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
      onPressed: () => Store.i.setDark(!dark),
    );
  }
}

class Voice {
  static final FlutterTts _tts = FlutterTts();
  static final AudioPlayer _ap = AudioPlayer();
  static bool _ready = false;

  static Future<void> say(String t, {double? pitch, double? rate}) async {
    if (!Store.i.voice) return;
    try {
      if (!_ready) {
        await _tts.setLanguage('en-US');
        _ready = true;
      }
      await _tts.stop();
      await _tts.setPitch(pitch ?? Store.i.pitch);
      await _tts.setSpeechRate(rate ?? Store.i.rate);
      await _tts.speak(t);
    } catch (_) {}
  }

  static Future<void> applause() async {
    if (!Store.i.sound) return;
    try {
      await _ap.play(AssetSource('applause.wav'));
    } catch (_) {}
  }
}

void haptic({bool strong = false}) {
  if (!Store.i.haptic) return;
  if (strong) {
    HapticFeedback.heavyImpact();
  } else {
    HapticFeedback.lightImpact();
  }
}

Color pillColor(String l) {
  if (l.endsWith('W')) return const Color(0xFFE53935);
  if (RegExp(r'^(Wd|Nb|B|Lb|P)').hasMatch(l)) return const Color(0xFFF57C00);
  if (l == '4') return const Color(0xFF2E9E4F);
  if (l == '6') return const Color(0xFF8E24AA);
  return const Color(0xFF607D8B);
}

/// Text field with a dropdown arrow on the right; the list opens just below the box.
class NameField extends StatefulWidget {
  final String label, initial;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final IconData icon;
  const NameField({
    super.key,
    required this.label,
    required this.options,
    required this.onChanged,
    this.initial = '',
    this.icon = Icons.person_outline,
  });

  @override
  State<NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<NameField> {
  late final TextEditingController c = TextEditingController(text: widget.initial);
  final MenuController _mc = MenuController();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final opts = widget.options;
      return MenuAnchor(
        controller: _mc,
        style: MenuStyle(
          minimumSize: WidgetStatePropertyAll(Size(box.maxWidth, 0)),
          maximumSize: WidgetStatePropertyAll(Size(box.maxWidth, 240)),
        ),
        menuChildren: opts.isEmpty
            ? [
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('No saved names yet. Type a name and it will be saved.'),
                )
              ]
            : [
                for (final o in opts)
                  MenuItemButton(
                    onPressed: () {
                      c.text = o;
                      widget.onChanged(o);
                    },
                    child: Text(o),
                  ),
              ],
        builder: (context, ctrl, _) => TextField(
          controller: c,
          maxLength: 200,
          textCapitalization: TextCapitalization.words,
          onChanged: widget.onChanged,
          decoration: InputDecoration(
            labelText: widget.label,
            counterText: '',
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              tooltip: 'Saved names',
              icon: Icon(ctrl.isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down),
              onPressed: () {
                FocusScope.of(context).unfocus();
                if (ctrl.isOpen) {
                  ctrl.close();
                } else {
                  ctrl.open();
                }
              },
            ),
          ),
        ),
      );
    });
  }
}

/// Simple stick-figure umpire signal. kind: wd | nb | lb | bye | out
class UmpireSignal extends StatelessWidget {
  final String kind;
  final double size;
  final Color color;
  const UmpireSignal(this.kind, {super.key, this.size = 36, this.color = Colors.white});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _UmpirePainter(kind, color));
}

class _UmpirePainter extends CustomPainter {
  final String kind;
  final Color color;
  _UmpirePainter(this.kind, this.color);

  @override
  void paint(Canvas canvas, Size sz) {
    final s = sz.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    final line = Paint()
      ..color = color
      ..strokeWidth = s * 0.075
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final fill = Paint()..color = color;
    canvas.drawCircle(p(0.5, 0.17), s * 0.1, fill); // head
    canvas.drawLine(p(0.5, 0.29), p(0.5, 0.62), line); // body
    final sh = p(0.5, 0.36); // shoulder
    switch (kind) {
      case 'wd': // both arms stretched out
        canvas.drawLine(sh, p(0.05, 0.36), line);
        canvas.drawLine(sh, p(0.95, 0.36), line);
        break;
      case 'nb': // one arm stretched out
        canvas.drawLine(sh, p(0.95, 0.36), line);
        canvas.drawLine(sh, p(0.36, 0.58), line);
        break;
      case 'bye': // one arm raised
        canvas.drawLine(sh, p(0.72, 0.03), line);
        canvas.drawLine(sh, p(0.36, 0.58), line);
        break;
      case 'lb': // hand touching raised knee
        canvas.drawLine(sh, p(0.66, 0.6), line);
        canvas.drawLine(sh, p(0.36, 0.58), line);
        break;
      default: // out: finger raised
        canvas.drawLine(sh, p(0.68, 0.04), line);
        canvas.drawLine(sh, p(0.36, 0.58), line);
        canvas.drawCircle(p(0.68, 0.04), s * 0.05, fill);
    }
    // legs
    canvas.drawLine(p(0.5, 0.62), p(0.36, 0.95), line);
    if (kind == 'lb') {
      canvas.drawLine(p(0.5, 0.62), p(0.7, 0.66), line);
      canvas.drawLine(p(0.7, 0.66), p(0.64, 0.92), line);
    } else {
      canvas.drawLine(p(0.5, 0.62), p(0.64, 0.95), line);
    }
  }

  @override
  bool shouldRepaint(covariant _UmpirePainter o) => o.kind != kind || o.color != color;
}
