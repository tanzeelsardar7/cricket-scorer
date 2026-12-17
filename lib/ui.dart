import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'store.dart';

void go(BuildContext c, Widget p) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => p));

void snack(BuildContext c, String m) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));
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

  static Future<void> say(String t, {double pitch = 1.0, double rate = 0.5}) async {
    if (!Store.i.voice) return;
    try {
      if (!_ready) {
        await _tts.setLanguage('en-US');
        _ready = true;
      }
      await _tts.stop();
      await _tts.setPitch(pitch);
      await _tts.setSpeechRate(rate);
      await _tts.speak(t);
    } catch (_) {}
  }

  static Future<void> applause() async {
    if (!Store.i.voice) return;
    try {
      await _ap.play(AssetSource('applause.wav'));
    } catch (_) {}
  }
}

/// Text field with a dropdown of suggestions (shows all suggestions on tap).
class NameField extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      initialValue: TextEditingValue(text: initial),
      optionsBuilder: (v) =>
          options.where((o) => o.toLowerCase().contains(v.text.toLowerCase())),
      onSelected: onChanged,
      fieldViewBuilder: (ctx, c, f, _) => TextField(
        controller: c,
        focusNode: f,
        maxLength: 200,
        textCapitalization: TextCapitalization.words,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          counterText: '',
          prefixIcon: Icon(icon),
          suffixIcon: options.isEmpty ? null : const Icon(Icons.arrow_drop_down),
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
