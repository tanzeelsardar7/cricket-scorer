import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'lists_pages.dart';
import 'share.dart';
import 'models.dart';
import 'setup_pages.dart';
import 'store.dart';
import 'ui.dart';

class ScoringPage extends StatefulWidget {
  final MatchData m;
  const ScoringPage(this.m, {super.key});
  @override
  State<ScoringPage> createState() => _ScoringPageState();
}

class _ScoringPageState extends State<ScoringPage> {
  MatchData get m => widget.m;
  Innings get inn => m.inn;
  bool get locked => inn.needsBowler || inn.needsBatsman || inn.done || m.finished;

  final ScrollController _overScroll = ScrollController();
  bool _busy = false;
  int _lastOverLen = -1;

  @override
  void dispose() {
    _overScroll.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (Store.i.keepAwake) WakelockPlus.enable();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !m.finished) _next();
    });
  }

  Future<void> _leave() async {
    if (m.finished) {
      Navigator.pop(context);
      return;
    }
    final ok = await confirm(context, 'Leave match?',
        'The match is saved. You can continue it from Resume Match.',
        ok: 'Leave');
    if (ok && mounted) Navigator.pop(context);
  }

  Future<void> _undo() async {
    if (m.finished) return;
    if (inn.undo.isEmpty) {
      snack(context, 'Nothing to undo');
      return;
    }
    if (Store.i.confirmUndo) {
      final ok = await confirm(context, 'Undo last ball?', 'The last scored ball will be removed.',
          ok: 'Undo');
      if (!ok || !mounted) return;
    }
    inn.undoLast();
    Store.i.saveMatches();
    setState(() {});
  }

  void _apply(String Function() f) {
    final say = f();
    haptic(strong: say.startsWith('Wicket') || say.startsWith('Four') || say.startsWith('Six'));
    Store.i.saveMatches();
    setState(() {});
    final key = say.startsWith('Six') || say.startsWith('Four') || say.startsWith('Wicket');
    final cm = Store.i.commentary;
    if (cm == 0 || (cm == 1 && key)) {
      if (say.startsWith('Six')) {
        Voice.say('Six! What a magnificent shot!', pitch: 1.2, rate: 0.42);
      } else {
        Voice.say(say);
      }
    }
    _next();
  }

  Future<void> _next() async {
    if (!mounted) return;
    if (inn.done) {
      await _inningsOver();
      return;
    }
    if (inn.needsBatsman) await _pickBatsman();
    if (mounted && !inn.needsBatsman && inn.needsBowler && !inn.done) await _pickBowler();
  }

  Future<void> _pickBatsman() async {
    final used =
        inn.batters.where((b) => !b.retired).map((b) => b.name.toLowerCase()).toSet();
    final avail =
        Store.i.playersOf(inn.batting).where((p) => !used.contains(p.toLowerCase())).toList();
    for (final b in inn.batters) {
      if (b.retired && !avail.any((p) => p.toLowerCase() == b.name.toLowerCase())) avail.add(b.name);
    }
    final res = await showDialog<List<Object>>(
        context: context, builder: (_) => _BatsmanDialog(avail));
    if (res == null || !mounted) return;
    inn.addBatter(res[0] as String, res[1] as bool);
    Store.i.rememberPlayer(inn.batting, res[0] as String);
    Store.i.saveMatches();
    setState(() {});
  }

  Future<void> _pickBowler() async {
    final res = await showDialog<Object>(context: context, builder: (_) => _BowlerDialog(inn));
    if (res == null || !mounted) return;
    inn.setBowler(res);
    if (res is String) Store.i.rememberPlayer(inn.bowling, res);
    Store.i.saveMatches();
    setState(() {});
  }

  Future<void> _inningsOver() async {
    if (!mounted || _busy) return;
    _busy = true;
    try {
      await _inningsOverCore();
    } finally {
      _busy = false;
    }
  }

  Future<void> _inningsOverCore() async {
    if (!mounted) return;
    if (m.cur == 0) {
      final a = inn;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Innings Break'),
          content: Text(
              '${a.batting} scored ${a.runs}/${a.wickets} in ${a.overs} overs.\n${a.bowling} need ${a.runs + 1} to win.'),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Start 2nd Innings')),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => SecondInningsPage(m)));
    } else {
      m.finish();
      Store.i.saveMatches();
      setState(() {});
      Voice.applause();
      Voice.say(m.winner.isEmpty ? 'The match is tied!' : '${m.result}. Congratulations ${m.winner}!');
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.emoji_events, size: 64, color: Color(0xFFFFB300)),
          title: Text(m.winner.isEmpty ? 'Match Tied' : '${m.winner} Won!',
              textAlign: TextAlign.center),
          content: Text(m.result, textAlign: TextAlign.center),
          actions: [
            if (m.winner.isEmpty && m.result == 'Match tied')
              TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                            builder: (_) => StartMatchPage(
                                teamA: m.teamA,
                                teamB: m.teamB,
                                overs: 1,
                                players: 3,
                                tag: 'Super Over',
                                ground: m.ground)));
                  },
                  child: const Text('Super over')),
            TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pushReplacement(
                      context, MaterialPageRoute(builder: (_) => ScorecardPage(m)));
                },
                child: const Text('Scorecard')),
            FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.popUntil(context, (r) => r.isFirst);
                },
                child: const Text('Home')),
          ],
        ),
      );
    }
  }

  void _run(int r) {
    if (locked) return;
    _apply(() => inn.ball(kind: 'run', r: r, maxBalls: inn.maxOvers * 6));
  }

  Future<void> _custom() async {
    if (locked) return;
    final res = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => const _CustomDialog());
    if (res == null) return;
    final v = res['v'] as int;
    if (res['pen'] == true) {
      _apply(() => inn.ball(kind: 'pen', r: v, maxBalls: inn.maxOvers * 6));
    } else {
      _apply(() => inn.ball(kind: 'run', r: v, maxBalls: inn.maxOvers * 6));
    }
  }

  Future<void> _extra(String k) async {
    if (locked) return;
    const opts = {
      'wd': [0, 1, 2, 3, 4],
      'nb': [0, 1, 2, 3, 4, 6],
      'bye': [1, 2, 3, 4],
      'lb': [1, 2, 3, 4],
    };
    const titles = {
      'wd': 'Wide + extra runs',
      'nb': 'No ball + runs off the bat',
      'bye': 'Byes',
      'lb': 'Leg byes',
    };
    if (k == 'nb') {
      final res = await showDialog<Map<String, dynamic>>(
          context: context, builder: (_) => const _NoBallDialog());
      if (res == null) return;
      _apply(() => inn.ball(
          kind: 'nb',
          r: res['r'] as int,
          nbType: res['type'] as String,
          freeHitOn: Store.i.freeHit,
          maxBalls: inn.maxOvers * 6));
      return;
    }
    final r = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titles[k]!),
        content: Wrap(spacing: 10, runSpacing: 10, children: [
          for (final o in opts[k]!)
            SizedBox(
              width: 56,
              height: 48,
              child: FilledButton.tonal(
                  onPressed: () => Navigator.pop(ctx, o),
                  child: Text('$o', style: const TextStyle(fontSize: 18))),
            ),
        ]),
      ),
    );
    if (r == null) return;
    _apply(() => inn.ball(kind: k, r: r, maxBalls: inn.maxOvers * 6));
  }

  Future<void> _wicket() async {
    if (locked) return;
    final res = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _WicketDialog(inn));
    if (res == null) return;
    if ((res['f'] as String).isNotEmpty) Store.i.rememberPlayer(inn.bowling, res['f'] as String);
    _apply(() => inn.ball(
          kind: 'wkt',
          delivery: res['del'],
          r: res['runs'],
          outType: res['type'],
          outNonStriker: res['non'],
          fielder: res['f'],
          freeHitOn: Store.i.freeHit,
          maxBalls: inn.maxOvers * 6,
        ));
  }

  bool get _hasBanner => m.finished || inn.done || inn.needsBatsman || inn.needsBowler;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: _leave),
          title: Text('${m.teamA} vs ${m.teamB}', style: const TextStyle(fontSize: 16), maxLines: 2),
          actions: [
            const ThemeButton(),
            IconButton(tooltip: 'Undo', icon: const Icon(Icons.undo), onPressed: _undo),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v.startsWith('tab')) {
                  go(context,
                      ScorecardPage(m, tab: int.parse(v.substring(3)), inningsIndex: m.cur));
                  return;
                }
                switch (v) {
                  case 'voice':
                    Store.i.setVoice(!Store.i.voice);
                    setState(() {});
                    break;
                  case 'share':
                    showShareSheet(context, m);
                    break;
                  case 'retire':
                    _retire();
                    break;
                  case 'revise':
                    _revise();
                    break;
                  case 'abandon':
                    _abandon();
                    break;
                  case 'settings':
                    go(context, const SettingsPage());
                    break;
                  case 'end':
                    _endInnings();
                    break;
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'tab0', child: Text('Batting scorecard')),
                const PopupMenuItem(value: 'tab1', child: Text('Bowling scorecard')),
                const PopupMenuItem(value: 'tab2', child: Text('Over scorecard')),
                const PopupMenuItem(value: 'tab3', child: Text('Partnerships')),
                const PopupMenuItem(value: 'tab4', child: Text('Extras & fall of wickets')),
                const PopupMenuItem(value: 'tab5', child: Text('Match summary')),
                PopupMenuItem(
                    value: 'voice',
                    child: Text(Store.i.voice ? 'Turn voice & sound off' : 'Turn voice & sound on')),
                const PopupMenuItem(value: 'retire', child: Text('Retire batsman')),
                const PopupMenuItem(value: 'revise', child: Text('Revise overs / target')),
                const PopupMenuItem(value: 'share', child: Text('Share (card / PDF)')),
                const PopupMenuItem(value: 'settings', child: Text('Settings')),
                const PopupMenuItem(value: 'end', child: Text('End innings')),
                const PopupMenuItem(value: 'abandon', child: Text('Abandon match')),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            // Fixed parts take about 480dp; the run buttons use the rest so no scrolling is needed.
            final fixed = 480.0 + (_hasBanner ? 60 : 0);
            final btn = ((box.maxHeight - fixed - 6) / 2).clamp(46.0, 76.0).toDouble();
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              child: Column(
                children: [
                  _scoreCard(),
                  const SizedBox(height: 6),
                  _batters(),
                  const SizedBox(height: 6),
                  _bowlerBox(),
                  const SizedBox(height: 6),
                  _banner(),
                  Opacity(
                    opacity: locked ? 0.4 : 1,
                    child: IgnorePointer(ignoring: locked, child: _pad(btn)),
                  ),
                  const SizedBox(height: 8),
                  Opacity(
                    opacity: locked ? 0.4 : 1,
                    child: IgnorePointer(ignoring: locked, child: _extrasRow()),
                  ),
                  const SizedBox(height: 8),
                  Opacity(
                    opacity: locked ? 0.4 : 1,
                    child: IgnorePointer(ignoring: locked, child: _outBtn()),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  Future<void> _retire() async {
    if (locked || inn.striker < 0 || inn.nonStriker < 0) return;
    final res = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _RetireDialog(inn));
    if (res == null || !mounted) return;
    inn.retire(nonStrikerSide: res['non'] as bool, out: res['out'] as bool);
    Store.i.saveMatches();
    setState(() {});
    _next();
  }

  Future<void> _revise() async {
    if (m.finished || inn.done) return;
    final res = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _ReviseDialog(inn));
    if (res == null || !mounted) return;
    final o = res['overs'] as int;
    inn.maxOvers = o;
    if (inn.limit > 0) inn.limit = (o / 5).ceil();
    if (inn.target > 0) inn.target = res['target'] as int;
    if (inn.balls >= o * 6 || (inn.target > 0 && inn.runs >= inn.target)) inn.endInnings();
    Store.i.saveMatches();
    setState(() {});
    snack(context, 'Overs and target updated');
    _next();
  }

  Future<void> _abandon() async {
    if (m.finished) return;
    final ok = await confirm(context, 'Abandon match?',
        'The match will be closed with no result (for example rain or bad light).',
        ok: 'Abandon');
    if (!ok || !mounted) return;
    m.abandon();
    Store.i.saveMatches();
    setState(() {});
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ScorecardPage(m)));
  }

  Future<void> _endInnings() async {
    if (m.finished || inn.done) return;
    final ok = await confirm(context, 'End innings?', 'The current innings will be closed.',
        ok: 'End');
    if (!ok || !mounted) return;
    inn.endInnings();
    Store.i.saveMatches();
    setState(() {});
    _next();
  }

  Widget _chipBtn(IconData icon, String label, VoidCallback onTap) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: cs.primary.withOpacity(0.14), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: cs.primary),
          const SizedBox(width: 3),
          Text(label,
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700, fontSize: 11)),
        ]),
      ),
    );
  }

  Widget _nameEdit(String name, bool bold, VoidCallback onEdit) {
    final cs = Theme.of(context).colorScheme;
    return Row(children: [
      Flexible(
        child: Text(name,
            style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: 14)),
      ),
      InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(Icons.edit, size: 14, color: cs.outline),
        ),
      ),
    ]);
  }

  Future<void> _renameBatter(int idx) async {
    final b = inn.batters[idx];
    final n = await showDialog<String>(
        context: context, builder: (_) => _RenameDialog('Edit batsman name', b.name));
    if (n == null || !mounted) return;
    if (inn.batters.any((x) => x != b && x.name.toLowerCase() == n.toLowerCase())) {
      snack(context, 'Another batsman already has this name');
      return;
    }
    final oldName = b.name;
    inn.renameBatter(idx, n);
    Store.i.renamePlayer(inn.batting, oldName, n);
    Store.i.saveMatches();
    setState(() {});
  }

  Future<void> _renameBowler(int idx) async {
    final b = inn.bowlers[idx];
    final n = await showDialog<String>(
        context: context, builder: (_) => _RenameDialog('Edit bowler name', b.name));
    if (n == null || !mounted) return;
    if (inn.bowlers.any((x) => x != b && x.name.toLowerCase() == n.toLowerCase())) {
      snack(context, 'Another bowler already has this name');
      return;
    }
    final oldName = b.name;
    inn.renameBowler(idx, n);
    Store.i.renamePlayer(inn.bowling, oldName, n);
    Store.i.saveMatches();
    setState(() {});
  }

  Widget _scoreCard() {
    final left = inn.maxOvers * 6 - inn.balls;
    const w = TextStyle(color: Colors.white);
    final second = inn.target > 0;
    final need = inn.target - inn.runs;
    final rrr = left > 0 ? (need * 6 / left).toStringAsFixed(2) : '-';
    Widget pill(String t) => Container(
          margin: const EdgeInsets.only(left: 6),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
          child: Text(t, style: w.copyWith(fontSize: 11, fontWeight: FontWeight.w700)),
        );
    Widget stat(String k, String v) => Expanded(
          child: Column(children: [
            Text(k, style: w.copyWith(fontSize: 9, color: Colors.white70)),
            Text(v, style: w.copyWith(fontWeight: FontWeight.w800, fontSize: 13)),
          ]),
        );
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF0E9F6E), Color(0xFF0B6E8F)]),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(inn.batting,
                      style: w.copyWith(fontWeight: FontWeight.w700, fontSize: 14))),
              pill('Innings ${m.cur + 1}'),
              if (second) pill('TARGET ${inn.target}'),
              if (inn.freeHit) pill('FREE HIT'),
            ]),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${inn.runs}/${inn.wickets}',
                  style: w.copyWith(fontSize: 30, fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('${inn.overs} / ${inn.maxOvers} ov', style: w.copyWith(fontSize: 13)),
              ),
              if (second)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4, left: 6),
                    child: Text('Need ${need < 0 ? 0 : need} off $left balls',
                        textAlign: TextAlign.right,
                        style: w.copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ),
            ]),
          ]),
        ),
        const Divider(color: Colors.white24, height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            stat('CRR', inn.crr.toStringAsFixed(2)),
            if (second) stat('RRR', rrr),
            stat('EXTRAS', '${inn.extras}'),
            stat("P'SHIP", '${inn.partRuns} (${inn.partBalls})'),
            if (!second) stat('BALLS LEFT', '$left'),
          ]),
        ),
      ]),
    );
  }

  Widget _batters() {
    final cs = Theme.of(context).colorScheme;
    final idx = [inn.striker, inn.nonStriker].where((i) => i >= 0).toList()..sort();
    Widget header = Row(children: [
      Expanded(
        child: Row(children: [
          const Text('Batsman', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(width: 8),
          _chipBtn(Icons.swap_horiz, 'Swap', () {
            if (locked) return;
            inn.swap();
            Store.i.saveMatches();
            setState(() {});
          }),
        ]),
      ),
      for (final h in ['R', 'B', '4s', '6s', 'SR']) cell(h, w: h == 'SR' ? 46 : 32, bold: true, size: 12),
    ]);
    Widget row(int i) {
      final b = inn.batters[i];
      final onStrike = i == inn.striker;
      return Container(
        margin: const EdgeInsets.only(top: 2),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: onStrike ? cs.primary.withOpacity(0.35) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(children: [
          Expanded(child: _nameEdit(b.name, onStrike, () => _renameBatter(i))),
          cell('${b.runs}', w: 32, bold: true),
          cell('${b.balls}', w: 32),
          cell('${b.fours}', w: 32),
          cell('${b.sixes}', w: 32),
          cell(b.sr.toStringAsFixed(1), w: 46, size: 12),
        ]),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(children: [
          header,
          for (final i in idx) row(i),
          if (idx.length < 2)
            const Padding(
              padding: EdgeInsets.all(6),
              child: Text('Select next batsman', style: TextStyle(fontStyle: FontStyle.italic)),
            ),
        ]),
      ),
    );
  }

  Future<void> _changeBowler() async {
    if (locked) return;
    final res = await showDialog<Object>(
        context: context, builder: (_) => _BowlerDialog(inn, change: true));
    if (res == null || !mounted) return;
    inn.replaceBowler(res);
    if (res is String) Store.i.rememberPlayer(inn.bowling, res);
    Store.i.saveMatches();
    setState(() {});
  }

  Widget _bowlerBox() {
    final cs = Theme.of(context).colorScheme;
    final b = inn.curBowler >= 0 ? inn.bowlers[inn.curBowler] : null;
    final legal = inn.thisOver
        .where((l) => !(l.startsWith('Wd') || l.startsWith('Nb') || l.startsWith('P')))
        .length;
    final empty = legal >= 6 ? 0 : 6 - legal;
    if (_lastOverLen != inn.thisOver.length) {
      _lastOverLen = inn.thisOver.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_overScroll.hasClients) {
          _overScroll.animateTo(_overScroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
        }
      });
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Row(children: [
                const Text('Bowler', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                const SizedBox(width: 8),
                _chipBtn(Icons.swap_horiz, 'Change', _changeBowler),
              ]),
            ),
            for (final h in ['O', 'M', 'R', 'W', 'ER']) cell(h, w: h == 'ER' ? 46 : 32, bold: true, size: 12),
          ]),
          const SizedBox(height: 2),
          Row(children: [
            Expanded(
                child: b == null
                    ? const Text('-')
                    : _nameEdit(b.name, false, () => _renameBowler(inn.curBowler))),
            cell(b?.overs ?? '0.0', w: 32),
            cell('${b?.maidens ?? 0}', w: 32),
            cell('${b?.runs ?? 0}', w: 32),
            cell('${b?.wickets ?? 0}', w: 32, bold: true),
            cell((b?.econ ?? 0).toStringAsFixed(1), w: 46, size: 12),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            const Text('This over', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            Expanded(
              child: SingleChildScrollView(
                controller: _overScroll,
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final l in inn.thisOver)
                    Container(
                      margin: const EdgeInsets.only(right: 5),
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      decoration: BoxDecoration(
                          color: pillColor(l), borderRadius: BorderRadius.circular(15)),
                      child: Text(l,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
                    ),
                  if (!inn.needsBowler)
                    for (int k = 0; k < empty; k++)
                      Container(
                        margin: const EdgeInsets.only(right: 5),
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.outline.withOpacity(0.5)),
                        ),
                      ),
                ]),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                  color: cs.primary.withOpacity(0.14), borderRadius: BorderRadius.circular(12)),
              child: Text('= ${inn.overRuns} Runs',
                  style: TextStyle(color: cs.primary, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _banner() {
    String? text, btn;
    if (m.finished) {
      text = 'Match finished: ${m.result}';
      btn = 'Scorecard';
    } else if (inn.done) {
      text = 'Innings complete';
      btn = m.cur == 0 ? 'Next Innings' : 'Result';
    } else if (inn.needsBatsman) {
      text = 'Wicket! Select the next batsman';
      btn = 'Select Batsman';
    } else if (inn.needsBowler) {
      text = 'Over ${inn.balls ~/ 6} Complete - Select next bowler';
      btn = 'Next Bowler';
    }
    if (text == null) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
          color: cs.tertiaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Expanded(
            child: Text(text,
                style: TextStyle(
                    color: cs.onTertiaryContainer, fontWeight: FontWeight.w700, fontSize: 13))),
        FilledButton(
          onPressed: m.finished ? () => go(context, ScorecardPage(m)) : _next,
          child: Text(btn!),
        ),
      ]),
    );
  }

  Widget _pad(double h) {
    const gap = 6.0;
    Widget sized(Widget w) => SizedBox(height: h, child: w);
    return Column(children: [
      Row(children: [
        Expanded(child: sized(_B('0', 'Dot', const Color(0xFF607D8B), () => _run(0)))),
        const SizedBox(width: gap),
        Expanded(child: sized(_B('1', 'Single', const Color(0xFF1E88E5), () => _run(1)))),
        const SizedBox(width: gap),
        Expanded(child: sized(_B('2', 'Double', const Color(0xFF1E88E5), () => _run(2)))),
        const SizedBox(width: gap),
        Expanded(child: sized(_B('3', 'Three', const Color(0xFF1E88E5), () => _run(3)))),
      ]),
      const SizedBox(height: gap),
      Row(children: [
        Expanded(flex: 5, child: sized(_B('4', 'Four', const Color(0xFF2E9E4F), () => _run(4)))),
        const SizedBox(width: gap),
        Expanded(flex: 6, child: sized(_B('6', 'Six', const Color(0xFF8E24AA), () => _run(6)))),
        const SizedBox(width: gap),
        Expanded(flex: 3, child: sized(_B('...', 'Custom', const Color(0xFFF57C00), _custom))),
      ]),
    ]);
  }

  Widget _outBtn() {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: Material(
        color: const Color(0xFFE53935),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _wicket,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              UmpireSignal('out', size: 26),
              SizedBox(width: 10),
              Text('OUT',
                  style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(width: 8),
              Text('Wicket', style: TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _extrasRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _E(const UmpireSignal('wd', size: 30), 'Wide', () => _extra('wd')),
        _E(const UmpireSignal('nb', size: 30), 'No ball', () => _extra('nb')),
        _E(const UmpireSignal('lb', size: 30), 'Leg bye', () => _extra('lb')),
        _E(const UmpireSignal('bye', size: 30), 'Bye', () => _extra('bye')),
      ],
    );
  }
}

class _B extends StatelessWidget {
  final String t, sub;
  final Color c;
  final VoidCallback onTap;
  const _B(this.t, this.sub, this.c, this.onTap);
  @override
  Widget build(BuildContext context) => Material(
        color: c,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(t,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ],
          ),
        ),
      );
}

class _E extends StatelessWidget {
  final Widget icon;
  final String sub;
  final VoidCallback onTap;
  const _E(this.icon, this.sub, this.onTap);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(children: [
          Material(
            color: const Color(0xFFF57C00),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 46, height: 46, child: Center(child: icon)),
            ),
          ),
          const SizedBox(height: 3),
          Text(sub, style: const TextStyle(fontSize: 11)),
        ]),
      );
}

class _CustomDialog extends StatefulWidget {
  const _CustomDialog();
  @override
  State<_CustomDialog> createState() => _CustomDialogState();
}

class _CustomDialogState extends State<_CustomDialog> {
  final c = TextEditingController();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  void _submit(bool pen) {
    final v = int.tryParse(c.text.trim());
    if (v == null || v < (pen ? 1 : 0) || v > 99) return;
    Navigator.pop(context, {'v': v, 'pen': pen});
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Custom runs'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Runs', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
                onPressed: () => _submit(false), child: const Text('Add runs off the bat')),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonal(
                onPressed: () => _submit(true), child: const Text('Add as penalty runs')),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ],
      );
}

class _BatsmanDialog extends StatefulWidget {
  final List<String> avail;
  const _BatsmanDialog(this.avail);
  @override
  State<_BatsmanDialog> createState() => _BatsmanDialogState();
}

class _BatsmanDialogState extends State<_BatsmanDialog> {
  final c = TextEditingController();
  bool asStriker = true;
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Select Next Batsman'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (widget.avail.isNotEmpty) ...[
                const Text('Available players', style: TextStyle(fontWeight: FontWeight.w700)),
                for (final p in widget.avail)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: Text(p),
                    onTap: () => setState(() => c.text = p),
                  ),
                const Divider(),
              ],
              TextField(
                controller: c,
                onChanged: (_) => setState(() {}),
                textCapitalization: TextCapitalization.words,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText: 'Batsman name',
                  counterText: '',
                  border: const OutlineInputBorder(),
                  suffixIcon: c.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear), onPressed: () => setState(() => c.clear())),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                ChoiceChip(showCheckmark: false, 
                    label: const Text('As striker'),
                    selected: asStriker,
                    onSelected: (_) => setState(() => asStriker = true)),
                ChoiceChip(showCheckmark: false, 
                    label: const Text('As non-striker'),
                    selected: !asStriker,
                    onSelected: (_) => setState(() => asStriker = false)),
              ]),
            ]),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: c.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, <Object>[c.text.trim(), asStriker]),
            child: const Text('Confirm'),
          ),
        ],
      );
}

class _BowlerDialog extends StatefulWidget {
  final Innings inn;
  final bool change;
  const _BowlerDialog(this.inn, {this.change = false});
  @override
  State<_BowlerDialog> createState() => _BowlerDialogState();
}

class _BowlerDialogState extends State<_BowlerDialog> {
  String name = '';

  bool _full(Bowler b) => widget.inn.limit > 0 && b.balls >= widget.inn.limit * 6;

  @override
  Widget build(BuildContext context) {
    final inn = widget.inn;
    final blocked = widget.change ? inn.curBowler : inn.lastBowler;
    final used = inn.bowlers.map((b) => b.name.toLowerCase()).toSet();
    final avail =
        Store.i.playersOf(inn.bowling).where((p) => !used.contains(p.toLowerCase())).toList();
    return AlertDialog(
      title: Text(widget.change ? 'Change bowler' : 'Over ${inn.balls ~/ 6} Complete'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                inn.limit > 0
                    ? 'Select bowler (max ${inn.limit} overs each)'
                    : 'Select bowler',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            for (int i = 0; i < inn.bowlers.length; i++)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(inn.bowlers[i].name),
                subtitle: Text(
                    'O ${inn.bowlers[i].overs}   M ${inn.bowlers[i].maidens}   R ${inn.bowlers[i].runs}   W ${inn.bowlers[i].wickets}${_full(inn.bowlers[i]) ? '   (quota full)' : ''}'),
                trailing: FilledButton.tonal(
                  onPressed: (i == blocked || _full(inn.bowlers[i]))
                      ? null
                      : () => Navigator.pop(context, i),
                  child: const Text('Select'),
                ),
              ),
            const Divider(),
            NameField(
              label: 'Enter new bowler',
              options: avail,
              onChanged: (v) => name = v,
              icon: Icons.sports_baseball_outlined,
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () {
                final n = name.trim();
                if (n.isEmpty) return;
                final cur = blocked >= 0 && blocked < inn.bowlers.length ? inn.bowlers[blocked].name : '';
                if (n.toLowerCase() == cur.toLowerCase()) {
                  snack(context,
                      widget.change ? 'This bowler is already bowling' : 'The same bowler cannot bowl two overs in a row');
                  return;
                }
                final ex = inn.bowlers.indexWhere((b) => b.name.toLowerCase() == n.toLowerCase());
                if (ex >= 0 && _full(inn.bowlers[ex])) {
                  snack(context, 'This bowler has completed the over limit');
                  return;
                }
                Navigator.pop(context, n);
              },
              child: const Text('Add & Select'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _WicketDialog extends StatefulWidget {
  final Innings inn;
  const _WicketDialog(this.inn);
  @override
  State<_WicketDialog> createState() => _WicketDialogState();
}

class _WicketDialogState extends State<_WicketDialog> {
  static const types = {
    'normal': ['Bowled', 'Caught', 'LBW', 'Run out', 'Stumped', 'Hit wicket'],
    'wd': ['Stumped', 'Run out', 'Hit wicket'],
    'nb': ['Run out'],
  };
  String del = 'normal', type = 'Bowled', fielder = '';
  bool non = false;
  int runs = 0;

  List<String> _opts() => (widget.inn.freeHit && del == 'normal') ? ['Run out'] : types[del]!;

  @override
  void initState() {
    super.initState();
    if (widget.inn.freeHit) type = 'Run out';
  }

  void _fixType() {
    if (!_opts().contains(type)) type = _opts().first;
    fielder = '';
    if (type != 'Run out') {
      runs = 0;
      non = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final inn = widget.inn;
    final bn = inn.striker >= 0 ? inn.batters[inn.striker].name : '';
    final nn = inn.nonStriker >= 0 ? inn.batters[inn.nonStriker].name : '';
    final needF = ['Caught', 'Run out', 'Stumped'].contains(type);
    return AlertDialog(
      title: const Text('Record Wicket'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Delivery', style: TextStyle(fontWeight: FontWeight.w700)),
            Wrap(spacing: 8, children: [
              for (final e in {'normal': 'Normal', 'wd': 'Wide', 'nb': 'No ball'}.entries)
                ChoiceChip(showCheckmark: false, 
                  label: Text(e.value),
                  selected: del == e.key,
                  onSelected: (_) => setState(() {
                    del = e.key;
                    _fixType();
                  }),
                ),
            ]),
            const SizedBox(height: 12),
            if (inn.freeHit)
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('FREE HIT: only a run out is possible',
                    style: TextStyle(color: Color(0xFFF57C00), fontWeight: FontWeight.w700)),
              ),
            const Text('How out?', style: TextStyle(fontWeight: FontWeight.w700)),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final t in _opts())
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(t),
                  selected: type == t,
                  onSelected: (_) => setState(() {
                    type = t;
                    _fixType();
                  }),
                ),
            ]),
            if (type == 'Run out') ...[
              const SizedBox(height: 8),
              const Text('Dismissed batsman', style: TextStyle(fontWeight: FontWeight.w700)),
              Wrap(spacing: 8, children: [
                ChoiceChip(showCheckmark: false, 
                    label: Text(bn), selected: !non, onSelected: (_) => setState(() => non = false)),
                ChoiceChip(showCheckmark: false, 
                    label: Text(nn), selected: non, onSelected: (_) => setState(() => non = true)),
              ]),
              const SizedBox(height: 8),
              const Text('Runs completed', style: TextStyle(fontWeight: FontWeight.w700)),
              Wrap(spacing: 8, children: [
                for (final r in [0, 1, 2, 3])
                  ChoiceChip(showCheckmark: false, 
                      label: Text('$r'), selected: runs == r, onSelected: (_) => setState(() => runs = r)),
              ]),
            ],
            if (needF) ...[
              const SizedBox(height: 12),
              NameField(
                key: ValueKey(type),
                label: type == 'Caught'
                    ? 'Catcher'
                    : (type == 'Run out' ? 'Thrown by / fielder' : 'Wicketkeeper'),
                options: Store.i.playersOf(inn.bowling),
                onChanged: (v) => fielder = v.trim(),
              ),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(
              context, {'del': del, 'type': type, 'non': non, 'runs': runs, 'f': fielder}),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  final String title, initial;
  const _RenameDialog(this.title, this.initial);
  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController c = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 200,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(counterText: '', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = c.text.trim();
              if (v.isNotEmpty) Navigator.pop(context, v);
            },
            child: const Text('Save'),
          ),
        ],
      );
}

class _NoBallDialog extends StatefulWidget {
  const _NoBallDialog();
  @override
  State<_NoBallDialog> createState() => _NoBallDialogState();
}

class _NoBallDialogState extends State<_NoBallDialog> {
  String type = 'bat';

  @override
  Widget build(BuildContext context) {
    final opts = type == 'bat' ? [0, 1, 2, 3, 4, 6] : [1, 2, 3, 4];
    return AlertDialog(
      title: const Text('No ball'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, children: [
          for (final e in {'bat': 'Off the bat', 'bye': 'Byes', 'lb': 'Leg byes'}.entries)
            ChoiceChip(
              showCheckmark: false,
              label: Text(e.value),
              selected: type == e.key,
              onSelected: (_) => setState(() => type = e.key),
            ),
        ]),
        const SizedBox(height: 14),
        Text(type == 'bat' ? 'Runs off the bat' : 'Runs', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final o in opts)
            SizedBox(
              width: 56,
              height: 48,
              child: FilledButton.tonal(
                  onPressed: () => Navigator.pop(context, {'type': type, 'r': o}),
                  child: Text('$o', style: const TextStyle(fontSize: 18))),
            ),
        ]),
      ]),
    );
  }
}

class _RetireDialog extends StatefulWidget {
  final Innings inn;
  const _RetireDialog(this.inn);
  @override
  State<_RetireDialog> createState() => _RetireDialogState();
}

class _RetireDialogState extends State<_RetireDialog> {
  bool non = false, out = false;

  @override
  Widget build(BuildContext context) {
    final inn = widget.inn;
    return AlertDialog(
      title: const Text('Retire batsman'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 4, children: [
          ChoiceChip(
              showCheckmark: false,
              label: Text(inn.batters[inn.striker].name),
              selected: !non,
              onSelected: (_) => setState(() => non = false)),
          ChoiceChip(
              showCheckmark: false,
              label: Text(inn.batters[inn.nonStriker].name),
              selected: non,
              onSelected: (_) => setState(() => non = true)),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 8, children: [
          ChoiceChip(
              showCheckmark: false,
              label: const Text('Retired hurt'),
              selected: !out,
              onSelected: (_) => setState(() => out = false)),
          ChoiceChip(
              showCheckmark: false,
              label: const Text('Retired out'),
              selected: out,
              onSelected: (_) => setState(() => out = true)),
        ]),
        const SizedBox(height: 8),
        Text(out ? 'Counts as a wicket.' : 'Can come back to bat later.',
            style: const TextStyle(fontSize: 12)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
            onPressed: () => Navigator.pop(context, {'non': non, 'out': out}),
            child: const Text('Confirm')),
      ],
    );
  }
}

class _ReviseDialog extends StatefulWidget {
  final Innings inn;
  const _ReviseDialog(this.inn);
  @override
  State<_ReviseDialog> createState() => _ReviseDialogState();
}

class _ReviseDialogState extends State<_ReviseDialog> {
  late final TextEditingController overs = TextEditingController(text: '${widget.inn.maxOvers}');
  late final TextEditingController target = TextEditingController(text: '${widget.inn.target}');

  @override
  void dispose() {
    overs.dispose();
    target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inn = widget.inn;
    return AlertDialog(
      title: const Text('Revise overs / target'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: overs,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Overs for this innings', border: OutlineInputBorder()),
        ),
        if (inn.target > 0) ...[
          const SizedBox(height: 12),
          TextField(
            controller: target,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Revised target', border: OutlineInputBorder()),
          ),
        ],
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final o = int.tryParse(overs.text.trim());
            final t = int.tryParse(target.text.trim()) ?? inn.target;
            if (o == null || o < 1 || o > 50) {
              snack(context, 'Overs must be between 1 and 50');
              return;
            }
            if (o * 6 < inn.balls) {
              snack(context, 'Already bowled more than $o overs');
              return;
            }
            if (inn.target > 0 && t < 1) {
              snack(context, 'Enter a valid target');
              return;
            }
            Navigator.pop(context, {'overs': o, 'target': t});
          },
          child: const Text('Update'),
        ),
      ],
    );
  }
}
