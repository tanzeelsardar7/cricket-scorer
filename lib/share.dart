import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'models.dart';
import 'ui.dart';

String matchStatus(MatchData m) {
  if (m.finished) return m.result;
  final i = m.inn;
  if (i.batters.isEmpty) return 'Waiting for opening players';
  if (i.target > 0) {
    return '${i.batting} need ${i.target - i.runs} from ${i.maxOvers * 6 - i.balls} balls';
  }
  return 'Innings ${m.cur + 1} in progress';
}

String matchText(MatchData m) {
  final b = StringBuffer('${m.teamA} vs ${m.teamB}${m.tag.isEmpty ? '' : ' (${m.tag})'}\n${m.ground} | ${m.date} | ${m.overs} overs\n');
  for (final i in m.innings) {
    b.writeln('${i.batting}: ${i.runs}/${i.wickets} (${i.overs} ov)');
  }
  b.write(matchStatus(m));
  return b.toString();
}

Future<File> matchPdf(MatchData m) async {
  final doc = pw.Document();
  final bold = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  pw.Widget h(String t) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
        child: pw.Text(t, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
      );
  pw.Widget table(List<String> headers, List<List<String>> data) => pw.TableHelper.fromTextArray(
        headers: headers,
        data: data,
        cellStyle: const pw.TextStyle(fontSize: 9),
        headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      );

  final c = <pw.Widget>[
    pw.Text('${m.teamA} vs ${m.teamB}',
        style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
    pw.Text('${m.ground} | ${m.date} | ${m.overs} overs'),
    pw.Text('${m.tossWinner} won the toss and chose to ${m.elected.toLowerCase()}'),
    pw.SizedBox(height: 4),
    pw.Text(m.finished ? m.result : 'Match in progress: ${matchStatus(m)}', style: bold),
  ];

  for (final i in m.innings) {
    c.add(h('${i.batting}  ${i.runs}/${i.wickets} (${i.overs} ov)'));
    c.add(table(
      ['Batter', 'How out', 'R', 'B', '4s', '6s', 'SR'],
      [
        for (final b in i.batters)
          [
            b.name,
            (b.out || b.retired) ? b.howOut : 'not out',
            '${b.runs}',
            '${b.balls}',
            '${b.fours}',
            '${b.sixes}',
            b.sr.toStringAsFixed(1),
          ],
      ],
    ));
    c.add(pw.SizedBox(height: 4));
    c.add(pw.Text(
        'Extras ${i.extras} (wd ${i.wides}, nb ${i.noBalls}, b ${i.byes}, lb ${i.legByes}, pen ${i.penalty})   '
        'Total ${i.runs}/${i.wickets} in ${i.overs} overs'));
    if (i.fow.isNotEmpty) {
      c.add(pw.SizedBox(height: 4));
      c.add(pw.Text('Fall of wickets: ${i.fow.join(',  ')}', style: const pw.TextStyle(fontSize: 9)));
    }
    c.add(h('${i.bowling} bowling'));
    c.add(table(
      ['Bowler', 'O', 'M', 'R', 'W', 'ER'],
      [
        for (final b in i.bowlers)
          [b.name, b.overs, '${b.maidens}', '${b.runs}', '${b.wickets}', b.econ.toStringAsFixed(1)],
      ],
    ));
    if (i.partnerships.isNotEmpty) {
      c.add(h('Partnerships'));
      c.add(table(
        ['Wicket', 'Batsmen', 'Runs', 'Balls'],
        [
          for (var k = 0; k < i.partnerships.length; k++)
            () {
              final p = i.partnerships[k].split('|');
              return ['${k + 1}', '${p[0]} & ${p[1]}', p[2], p[3]];
            }(),
        ],
      ));
    }
    final overs = i.overDetails();
    if (overs.isNotEmpty) {
      c.add(h('Over by over'));
      c.add(table(
        ['Over', 'Bowler', 'Runs', 'Balls'],
        [
          for (final o in overs)
            ['${o['n']}', '${o['b']}', '${o['r']}', (o['l'] as List<String>).join('  ')],
        ],
      ));
    }
  }

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(28),
    build: (_) => c,
  ));
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/scorecard_${m.id}.pdf');
  await f.writeAsBytes(await doc.save());
  return f;
}

Future<void> sharePdf(BuildContext context, MatchData m) async {
  try {
    final f = await matchPdf(m);
    await Share.shareXFiles(
      [XFile(f.path, mimeType: 'application/pdf')],
      subject: '${m.teamA} vs ${m.teamB}',
      text: matchText(m),
    );
  } catch (_) {
    if (context.mounted) snack(context, 'Could not create the PDF');
  }
}

void showShareSheet(BuildContext context, MatchData m) {
  showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Share match', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.image_outlined),
          title: const Text('Summary card (image)'),
          onTap: () {
            Navigator.pop(ctx);
            showDialog(context: context, builder: (_) => _CardDialog(m));
          },
        ),
        ListTile(
          leading: const Icon(Icons.picture_as_pdf_outlined),
          title: const Text('Full scorecard (PDF)'),
          onTap: () {
            Navigator.pop(ctx);
            sharePdf(context, m);
          },
        ),
        ListTile(
          leading: const Icon(Icons.text_snippet_outlined),
          title: const Text('Score as text'),
          onTap: () {
            Navigator.pop(ctx);
            Share.share(matchText(m));
          },
        ),
      ]),
    ),
  );
}

class _CardDialog extends StatefulWidget {
  final MatchData m;
  const _CardDialog(this.m);
  @override
  State<_CardDialog> createState() => _CardDialogState();
}

class _CardDialogState extends State<_CardDialog> {
  final GlobalKey _key = GlobalKey();
  bool busy = false;

  Future<void> _share() async {
    setState(() => busy = true);
    try {
      final b = _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/summary_${widget.m.id}.png');
      await f.writeAsBytes(data!.buffer.asUint8List());
      await Share.shareXFiles([XFile(f.path, mimeType: 'image/png')],
          text: matchText(widget.m));
    } catch (_) {
      if (mounted) snack(context, 'Could not create the image');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(14),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          RepaintBoundary(key: _key, child: MatchShareCard(widget.m)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                  onPressed: () => Navigator.pop(context), child: const Text('Close')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: busy ? null : _share,
                icon: const Icon(Icons.share),
                label: const Text('Share'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class MatchShareCard extends StatelessWidget {
  final MatchData m;
  const MatchShareCard(this.m, {super.key});

  static const _bg = Color(0xFF01410F);
  static const _lime = Color(0xFF9BEF4C);

  Widget _team(String name) {
    Innings? inn;
    for (final i in m.innings) {
      if (i.batting == name) inn = i;
    }
    final won = m.finished && m.winner == name;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        if (won)
          const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Icon(Icons.emoji_events, size: 18, color: Color(0xFFFFB300))),
        Expanded(
          child: Text(name,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: won ? FontWeight.w800 : FontWeight.w600)),
        ),
        if (inn == null)
          const Text('Yet to bat', style: TextStyle(color: Colors.white70))
        else ...[
          Text('${inn.runs}/${inn.wickets}',
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(width: 6),
          Text('(${inn.overs})', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    Batter? tb;
    String tbTeam = '';
    Bowler? tw;
    String twTeam = '';
    for (final i in m.innings) {
      for (final b in i.batters) {
        if (tb == null || b.runs > tb.runs) {
          tb = b;
          tbTeam = i.batting;
        }
      }
      for (final b in i.bowlers) {
        if (tw == null || b.wickets > tw.wickets || (b.wickets == tw.wickets && b.runs < tw.runs)) {
          tw = b;
          twTeam = i.bowling;
        }
      }
    }
    const small = TextStyle(color: Colors.white70, fontSize: 12);
    return Container(
      width: 340,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
      decoration: BoxDecoration(color: _bg, borderRadius: BorderRadius.circular(20)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/splash_logo.png', height: 120),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: m.finished ? Colors.white24 : const Color(0xFFE53935),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(m.tag.isNotEmpty ? m.tag.toUpperCase() : (m.finished ? 'FINAL' : 'LIVE'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
        ),
        const SizedBox(height: 10),
        _team(m.teamA),
        _team(m.teamB),
        const Divider(color: Colors.white24, height: 22),
        Text(matchStatus(m),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _lime, fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (tb != null)
          Text('Top batsman: ${tb.name} ${tb.runs} (${tb.balls})  $tbTeam',
              textAlign: TextAlign.center, style: small),
        if (tw != null)
          Text('Top bowler: ${tw.name} ${tw.wickets}/${tw.runs} (${tw.overs} ov)  $twTeam',
              textAlign: TextAlign.center, style: small),
        const SizedBox(height: 8),
        Text('${m.ground}  |  ${m.date}  |  ${m.overs} overs',
            textAlign: TextAlign.center, style: small),
        const SizedBox(height: 6),
        const Text('Scored with Scorebook', style: TextStyle(color: Colors.white38, fontSize: 10)),
      ]),
    );
  }
}
