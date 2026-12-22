import 'package:flutter/material.dart';
import 'lists_pages.dart';
import 'models.dart';
import 'scoring_page.dart';
import 'store.dart';
import 'ui.dart';

/// Opens a match at the right screen (setup, scoring or scorecard).
void openMatch(BuildContext c, MatchData m) {
  Widget page;
  if (m.finished) {
    page = ScorecardPage(m);
  } else {
    final i = m.inn;
    if (i.done && m.cur == 0) {
      page = SecondInningsPage(m);
    } else if (i.done) {
      m.finish();
      Store.i.saveMatches();
      page = ScorecardPage(m);
    } else if (i.batters.isEmpty) {
      page = OpeningPage(m);
    } else {
      page = ScoringPage(m);
    }
  }
  go(c, page);
}

class StartMatchPage extends StatefulWidget {
  final String? teamA, teamB;
  final int? overs, players;
  final String? tag, ground;
  final Tournament? tournament;
  final int? fixtureIndex;
  const StartMatchPage(
      {super.key,
      this.teamA,
      this.teamB,
      this.overs,
      this.players,
      this.tag,
      this.ground,
      this.tournament,
      this.fixtureIndex});

  @override
  State<StartMatchPage> createState() => _StartMatchPageState();
}

class _StartMatchPageState extends State<StartMatchPage> {
  late String ta = widget.teamA ?? '';
  late String tb = widget.teamB ?? '';
  late String gr = widget.ground ?? Store.i.defGround;
  late final TextEditingController playersC =
      TextEditingController(text: '${widget.players ?? Store.i.defPlayers}');
  late final TextEditingController overs =
      TextEditingController(
          text: widget.overs?.toString() ?? (Store.i.defOvers > 0 ? '${Store.i.defOvers}' : ''));
  String? toss, elected;
  bool limitOn = Store.i.overLimit, limitEdited = false;
  final TextEditingController limitC = TextEditingController();

  void _sync() {
    final o = int.tryParse(overs.text.trim());
    if (o != null && o > 0 && !limitEdited) limitC.text = '${(o / 5).ceil()}';
  }

  @override
  void initState() {
    super.initState();
    overs.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    playersC.dispose();
    limitC.dispose();
    overs.dispose();
    super.dispose();
  }

  void _start() {
    final a = ta.trim(), b = tb.trim(), g = gr.trim();
    final o = int.tryParse(overs.text.trim());
    if (a.isEmpty || b.isEmpty) {
      snack(context, 'Enter both team names');
      return;
    }
    if (a.toLowerCase() == b.toLowerCase()) {
      snack(context, 'Team names must be different');
      return;
    }
    if (g.isEmpty) {
      snack(context, 'Enter the ground name');
      return;
    }
    if (o == null || o < 1 || o > 50) {
      snack(context, 'Overs must be between 1 and 50');
      return;
    }
    if (toss == null) {
      snack(context, 'Select the toss winner');
      return;
    }
    if (elected == null) {
      snack(context, 'Select bat or bowl');
      return;
    }
    final pl = int.tryParse(playersC.text.trim());
    if (pl == null || pl < 2 || pl > 15) {
      snack(context, 'Players per side must be between 2 and 15');
      return;
    }
    int lim = 0;
    if (limitOn) {
      lim = int.tryParse(limitC.text.trim()) ?? (o / 5).ceil();
      if (lim < 1 || lim > o) {
        snack(context, 'Bowler over limit must be between 1 and $o');
        return;
      }
    }
    final m = MatchData(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      teamA: a,
      teamB: b,
      ground: g,
      date: fmtDate(DateTime.now()),
      overs: o,
      tossWinner: toss!,
      elected: elected!,
      tournamentId: widget.tournament?.id,
    );
    m.innings.add(Innings(m.batFirst, m.bowlFirst, maxOvers: o, limit: lim, maxWickets: pl - 1));
    m.tag = widget.tag ?? '';
    if (widget.tournament != null && widget.fixtureIndex != null) {
      final st = widget.tournament!.fixtures[widget.fixtureIndex!].stage;
      if (st != 'League') m.tag = st;
    }
    Store.i.rememberTeam(a);
    Store.i.rememberTeam(b);
    Store.i.rememberGround(g);
    Store.i.matches.add(m);
    Store.i.saveMatches();
    if (widget.tournament != null && widget.fixtureIndex != null) {
      widget.tournament!.fixtures[widget.fixtureIndex!].matchId = m.id;
      Store.i.saveTournaments();
    }
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => OpeningPage(m)));
  }

  @override
  Widget build(BuildContext context) {
    final names = Store.i.teams.map((t) => t.name).toList();
    final a = ta.trim(), b = tb.trim();
    if (toss != null && toss != a && toss != b) toss = null;
    return Scaffold(
      appBar: AppBar(title: const Text('Start Match'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          NameField(
            label: 'Team A',
            options: names.where((n) => n.toLowerCase() != tb.trim().toLowerCase()).toList(),
            initial: ta,
            icon: Icons.shield_outlined,
            onChanged: (v) => setState(() => ta = v),
          ),
          const SizedBox(height: 14),
          NameField(
            label: 'Team B',
            options: names.where((n) => n.toLowerCase() != ta.trim().toLowerCase()).toList(),
            initial: tb,
            icon: Icons.shield_outlined,
            onChanged: (v) => setState(() => tb = v),
          ),
          const SizedBox(height: 14),
          NameField(
            label: 'Ground',
            options: Store.i.grounds,
            initial: gr,
            icon: Icons.stadium_outlined,
            onChanged: (v) => gr = v,
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: TextField(
                controller: overs,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Overs (1 - 50)',
                  prefixIcon: Icon(Icons.timer_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Chip(
              avatar: const Icon(Icons.calendar_today, size: 16),
              label: Text(fmtDate(DateTime.now())),
            ),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: playersC,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Players per side (2 - 15)',
              prefixIcon: Icon(Icons.groups_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bowler over limit'),
            subtitle: const Text('Default: total overs / 5 per bowler'),
            value: limitOn,
            onChanged: (v) => setState(() => limitOn = v),
          ),
          if (limitOn)
            TextField(
              controller: limitC,
              keyboardType: TextInputType.number,
              onChanged: (_) => limitEdited = true,
              decoration: const InputDecoration(
                labelText: 'Max overs per bowler',
                prefixIcon: Icon(Icons.sports_baseball_outlined),
                border: OutlineInputBorder(),
              ),
            ),
          const SizedBox(height: 22),
          if (a.isNotEmpty && b.isNotEmpty) ...[
            const Text('Toss won by', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 10, children: [
              for (final t in [a, b])
                ChoiceChip(showCheckmark: false, 
                  label: Text(t),
                  selected: toss == t,
                  onSelected: (_) => setState(() => toss = t),
                ),
            ]),
            const SizedBox(height: 18),
          ],
          const Text('Elected to', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 10, children: [
            for (final e in ['Bat', 'Bowl'])
              ChoiceChip(showCheckmark: false, 
                label: Text(e),
                selected: elected == e,
                onSelected: (_) => setState(() => elected = e),
              ),
          ]),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.arrow_forward),
            label: const Padding(padding: EdgeInsets.all(12), child: Text('Next')),
          ),
        ],
      ),
    );
  }
}

class OpeningPage extends StatefulWidget {
  final MatchData m;
  const OpeningPage(this.m, {super.key});
  @override
  State<OpeningPage> createState() => _OpeningPageState();
}

class _OpeningPageState extends State<OpeningPage> {
  String s = '', ns = '', bw = '';

  List<String> _opts(String team, String exclude) => Store.i
      .playersOf(team)
      .where((p) => p.toLowerCase() != exclude.trim().toLowerCase())
      .toList();

  void _go() {
    final a = s.trim(), b = ns.trim(), c = bw.trim();
    if (a.isEmpty || b.isEmpty || c.isEmpty) {
      snack(context, 'Enter striker, non-striker and bowler');
      return;
    }
    if (a.toLowerCase() == b.toLowerCase()) {
      snack(context, 'Striker and non-striker must be different');
      return;
    }
    final i = widget.m.inn;
    i.batters = [Batter(a), Batter(b)];
    i.striker = 0;
    i.nonStriker = 1;
    i.bowlers = [Bowler(c)];
    i.curBowler = 0;
    Store.i.rememberPlayer(i.batting, a);
    Store.i.rememberPlayer(i.batting, b);
    Store.i.rememberPlayer(i.bowling, c);
    Store.i.saveMatches();
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => ScoringPage(widget.m)));
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final i = m.inn;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Select Opening Players'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(children: [
              Icon(Icons.info_outline, color: cs.onPrimaryContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Innings ${m.cur + 1}: ${i.batting} batting, ${i.bowling} bowling'
                  '${i.target > 0 ? '\nTarget: ${i.target}' : ''}',
                  style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          NameField(
              label: 'Striker',
              options: _opts(i.batting, ns),
              onChanged: (v) => setState(() => s = v),
              icon: Icons.sports_cricket),
          const SizedBox(height: 14),
          NameField(
              label: 'Non-striker',
              options: _opts(i.batting, s),
              onChanged: (v) => setState(() => ns = v),
              icon: Icons.sports_cricket),
          const SizedBox(height: 14),
          NameField(
              label: 'Opening bowler',
              options: Store.i.playersOf(i.bowling),
              onChanged: (v) => setState(() => bw = v),
              icon: Icons.sports_baseball_outlined),
          const SizedBox(height: 26),
          FilledButton.icon(
            onPressed: _go,
            icon: const Icon(Icons.play_arrow),
            label: const Padding(padding: EdgeInsets.all(12), child: Text('Start Scoring')),
          ),
        ],
      ),
    );
  }
}

/// Asks for the second innings details (target, overs, bowler limit).
class SecondInningsPage extends StatefulWidget {
  final MatchData m;
  const SecondInningsPage(this.m, {super.key});
  @override
  State<SecondInningsPage> createState() => _SecondInningsPageState();
}

class _SecondInningsPageState extends State<SecondInningsPage> {
  late final TextEditingController target =
      TextEditingController(text: '${widget.m.innings[0].runs + 1}');
  late final TextEditingController overs =
      TextEditingController(text: '${widget.m.innings[0].maxOvers}');
  final TextEditingController limitC = TextEditingController();
  late bool limitOn = widget.m.innings[0].limit > 0;
  bool limitEdited = false;

  void _sync() {
    final o = int.tryParse(overs.text.trim());
    if (o != null && o > 0 && !limitEdited) limitC.text = '${(o / 5).ceil()}';
  }

  @override
  void initState() {
    super.initState();
    overs.addListener(_sync);
    _sync();
    final l = widget.m.innings[0].limit;
    if (l > 0 && overs.text == '${widget.m.innings[0].maxOvers}') limitC.text = '$l';
  }

  @override
  void dispose() {
    target.dispose();
    overs.dispose();
    limitC.dispose();
    super.dispose();
  }

  void _next() {
    final t = int.tryParse(target.text.trim());
    final o = int.tryParse(overs.text.trim());
    if (t == null || t < 1) {
      snack(context, 'Enter a valid target');
      return;
    }
    if (o == null || o < 1 || o > 50) {
      snack(context, 'Overs must be between 1 and 50');
      return;
    }
    int lim = 0;
    if (limitOn) {
      lim = int.tryParse(limitC.text.trim()) ?? (o / 5).ceil();
      if (lim < 1 || lim > o) {
        snack(context, 'Bowler over limit must be between 1 and $o');
        return;
      }
    }
    widget.m.startSecond(target: t, overs: o, limit: lim);
    Store.i.saveMatches();
    Navigator.pushReplacement(
        context, MaterialPageRoute(builder: (_) => OpeningPage(widget.m)));
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.m.innings[0];
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Second Innings'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: cs.primaryContainer, borderRadius: BorderRadius.circular(14)),
            child: Text(
              '${f.batting} scored ${f.runs}/${f.wickets} in ${f.overs} overs.\n'
              '${f.bowling} will bat now.',
              style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: target,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Target (runs to win)',
                prefixIcon: Icon(Icons.flag_outlined),
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: overs,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Overs (1 - 50)',
                prefixIcon: Icon(Icons.timer_outlined),
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Bowler over limit'),
            subtitle: const Text('Default: total overs / 5 per bowler'),
            value: limitOn,
            onChanged: (v) => setState(() => limitOn = v),
          ),
          if (limitOn)
            TextField(
              controller: limitC,
              keyboardType: TextInputType.number,
              onChanged: (_) => limitEdited = true,
              decoration: const InputDecoration(
                  labelText: 'Max overs per bowler',
                  prefixIcon: Icon(Icons.sports_baseball_outlined),
                  border: OutlineInputBorder()),
            ),
          const SizedBox(height: 26),
          FilledButton.icon(
            onPressed: _next,
            icon: const Icon(Icons.arrow_forward),
            label: const Padding(padding: EdgeInsets.all(12), child: Text('Next')),
          ),
        ],
      ),
    );
  }
}
