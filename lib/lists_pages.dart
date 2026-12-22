import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';
import 'setup_pages.dart';
import 'share.dart';
import 'store.dart';
import 'ui.dart';

class MatchCard extends StatelessWidget {
  final MatchData m;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  const MatchCard({super.key, required this.m, required this.onTap, this.onDelete});

  Widget _team(BuildContext context, String name) {
    Innings? inn;
    for (final i in m.innings) {
      if (i.batting == name) inn = i;
    }
    final won = m.finished && m.winner == name;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        if (won)
          const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Icon(Icons.emoji_events, size: 18, color: Color(0xFFFFB300))),
        Expanded(
            child: Text(name,
                style: TextStyle(fontWeight: won ? FontWeight.w800 : FontWeight.w600, fontSize: 15))),
        if (inn == null)
          const Text('Yet to bat', style: TextStyle(color: Colors.grey))
        else ...[
          Text('${inn.runs}/${inn.wickets}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          const SizedBox(width: 6),
          Text('(${inn.overs} ov)', style: const TextStyle(fontSize: 12)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final i = m.inn;
    String status;
    if (m.finished) {
      status = m.result;
    } else if (i.batters.isEmpty) {
      status = 'Waiting for opening players';
    } else if (i.target > 0) {
      status = '${i.batting} need ${i.target - i.runs} from ${i.maxOvers * 6 - i.balls} balls';
    } else {
      status = 'Innings ${m.cur + 1} in progress';
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: m.finished ? cs.surfaceContainerHighest : const Color(0xFFE53935),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(m.tag.isNotEmpty ? '${m.tag.toUpperCase()}  ${m.finished ? 'COMPLETED' : 'LIVE'}' : (m.finished ? 'COMPLETED' : 'LIVE'),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: m.finished ? cs.onSurfaceVariant : Colors.white)),
              ),
              const Spacer(),
              Text(m.date, style: const TextStyle(fontSize: 12)),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Share',
                  icon: const Icon(Icons.share_outlined, size: 20),
                  onPressed: () => showShareSheet(context, m)),
              if (onDelete != null)
                IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: onDelete),
            ]),
            const SizedBox(height: 6),
            _team(context, m.teamA),
            _team(context, m.teamB),
            const Divider(height: 18),
            Text(status,
                style: TextStyle(fontWeight: FontWeight.w700, color: cs.primary, fontSize: 13)),
            const SizedBox(height: 3),
            Text('${m.ground}  |  ${m.overs} overs  |  ${m.tossWinner} won the toss, chose to ${m.elected.toLowerCase()}',
                style: const TextStyle(fontSize: 11)),
          ]),
        ),
      ),
    );
  }
}

Future<void> _deleteMatch(BuildContext c, MatchData m) async {
  if (await confirm(c, 'Delete match?', 'This cannot be undone.', ok: 'Delete')) {
    Store.i.matches.remove(m);
    Store.i.saveMatches();
  }
}

class ResumePage extends StatelessWidget {
  const ResumePage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final l = Store.i.matches.where((m) => !m.finished).toList().reversed.toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Resume Match'), actions: const [ThemeButton()]),
          body: l.isEmpty
              ? const Center(child: Text('No ongoing matches'))
              : ListView(padding: const EdgeInsets.all(12), children: [
                  for (final m in l)
                    MatchCard(
                        m: m,
                        onTap: () => openMatch(context, m),
                        onDelete: () => _deleteMatch(context, m)),
                ]),
        );
      },
    );
  }
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final l = Store.i.matches
            .where((m) =>
                m.finished &&
                '${m.teamA} ${m.teamB} ${m.ground} ${m.tag} ${m.date}'
                    .toLowerCase()
                    .contains(q.toLowerCase()))
            .toList()
            .reversed
            .toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Match History'), actions: const [ThemeButton()]),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: TextField(
                onChanged: (v) => setState(() => q = v),
                decoration: const InputDecoration(
                    hintText: 'Search team, ground or date',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder()),
              ),
            ),
            Expanded(
              child: l.isEmpty
                  ? Center(child: Text(q.isEmpty ? 'No completed matches yet' : 'No matches found'))
                  : ListView(padding: const EdgeInsets.all(12), children: [
                      for (final m in l)
                        MatchCard(
                            m: m,
                            onTap: () => go(context, ScorecardPage(m)),
                            onDelete: () => _deleteMatch(context, m)),
                    ]),
            ),
          ]),
        );
      },
    );
  }
}

class ScorecardPage extends StatefulWidget {
  final MatchData m;
  final int tab;
  final int? inningsIndex;
  const ScorecardPage(this.m, {super.key, this.tab = 0, this.inningsIndex});
  @override
  State<ScorecardPage> createState() => _ScorecardPageState();
}

class _ScorecardPageState extends State<ScorecardPage> {
  MatchData get m => widget.m;
  late int idx = widget.inningsIndex ?? widget.m.innings.length - 1;

  Widget _head(List<String> h) => Row(children: [
        Expanded(child: Text(h.first, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
        for (final x in h.skip(1)) cell(x, w: x.length > 2 ? 44 : 34, bold: true, size: 12),
      ]);

  Widget _batting(Innings i) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${i.batting}  ${i.runs}/${i.wickets}  (${i.overs} ov)',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const Divider(),
          _head(['Batter', 'R', 'B', '4s', '6s', 'SR']),
          for (final b in i.batters)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(b.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text((b.out || b.retired) ? b.howOut : 'not out',
                        style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  ]),
                ),
                cell('${b.runs}', w: 34, bold: true),
                cell('${b.balls}', w: 34),
                cell('${b.fours}', w: 34),
                cell('${b.sixes}', w: 34),
                cell(b.sr.toStringAsFixed(1), w: 44, size: 12),
              ]),
            ),
          const Divider(),
          Text('Extras ${i.extras}  (wd ${i.wides}, nb ${i.noBalls}, b ${i.byes}, lb ${i.legByes}, pen ${i.penalty})',
              style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text('Total ${i.runs}/${i.wickets} in ${i.overs} overs',
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  Widget _bowling(Innings i) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${i.bowling} bowling',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const Divider(),
          _head(['Bowler', 'O', 'M', 'R', 'W', 'ER']),
          for (final b in i.bowlers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                cell(b.overs, w: 34),
                cell('${b.maidens}', w: 34),
                cell('${b.runs}', w: 34),
                cell('${b.wickets}', w: 34, bold: true),
                cell(b.econ.toStringAsFixed(1), w: 44, size: 12),
              ]),
            ),
        ]),
      ),
    );
  }

  static const _bold = TextStyle(fontWeight: FontWeight.w700);

  Widget _pill(String l) => Container(
        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(color: pillColor(l), borderRadius: BorderRadius.circular(14)),
        child: Text(l,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
      );

  List<Map<String, dynamic>> _overList(Innings i) => i.overDetails();

  Widget _overs(Innings i) {
    final l = _overList(i);
    if (l.isEmpty) return const Center(child: Text('No overs bowled yet'));
    var mx = 1;
    for (final e in l) {
      if ((e['r'] as int) > mx) mx = e['r'] as int;
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final e in l)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Over ${e['n']}${e['live'] == true ? ' (in progress)' : ''}', style: _bold),
                const SizedBox(width: 8),
                Expanded(child: Text('${e['b']}', style: const TextStyle(fontSize: 12))),
                Text('${e['r']} runs', style: _bold),
              ]),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final x in (e['l'] as List<String>))
                    Padding(padding: const EdgeInsets.only(right: 6), child: _pill(x)),
                ]),
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                  value: (e['r'] as int) / mx,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4)),
            ]),
          ),
        ),
    ]);
  }

  static const _colA = Color(0xFF1E88E5);
  static const _colB = Color(0xFFF57C00);

  Widget _ballDot(String token) {
    final owner = token[0];
    final label = token.substring(1);
    final c = owner == 'a' ? _colA : (owner == 'b' ? _colB : Colors.grey);
    return Container(
      margin: const EdgeInsets.only(right: 5),
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(15)),
      child: Text(label,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
    );
  }

  Widget _legend(Color c, String t) => Row(children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(child: Text(t, style: const TextStyle(fontSize: 13))),
      ]);

  Widget _parts(Innings i) {
    // each row: label, nameA, nameB, runs, balls, ra, ba, rb, bb, ex, tokens
    final rows = <List<String>>[];
    for (var k = 0; k < i.partnerships.length; k++) {
      final p = i.partnerships[k].split('|');
      String g(int x, [String d = '']) => x < p.length ? p[x] : d;
      rows.add(['Wicket ${k + 1}', g(0), g(1), g(2, '0'), g(3, '0'), g(4, '-1'), g(5, '0'),
          g(6, '0'), g(7, '0'), g(8, '0'), g(9)]);
    }
    if (i.pA >= 0 && i.pB >= 0 && i.pA < i.batters.length && i.pB < i.batters.length &&
        (i.partRuns > 0 || i.partBalls > 0)) {
      rows.add(['Unbeaten', i.batters[i.pA].name, i.batters[i.pB].name, '${i.partRuns}',
          '${i.partBalls}', '${i.pRa}', '${i.pBa}', '${i.pRb}', '${i.pBb}', '${i.pEx}',
          i.pBalls.join(';')]);
    }
    if (rows.isEmpty) return const Center(child: Text('No partnerships yet'));
    var mx = 1;
    for (final r in rows) {
      final v = int.tryParse(r[3]) ?? 0;
      if (v > mx) mx = v;
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final r in rows)
        Card(
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 12),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: Row(children: [
                Text(r[0], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text('${r[3]} runs (${r[4]} balls)', style: _bold),
              ]),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r[1]} & ${r[2]}', style: const TextStyle(fontSize: 15)),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                      value: (int.tryParse(r[3]) ?? 0) / mx,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4)),
                ]),
              ),
              children: [
                if ((int.tryParse(r[5]) ?? -1) < 0)
                  const Text('Detailed contribution is not available for this partnership.')
                else ...[
                  Builder(builder: (context) {
                    final ra = int.tryParse(r[5]) ?? 0;
                    final rb = int.tryParse(r[7]) ?? 0;
                    final ex = int.tryParse(r[9]) ?? 0;
                    final total = ra + rb + ex;
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: SizedBox(
                        height: 14,
                        child: Row(children: [
                          if (ra > 0) Expanded(flex: ra, child: Container(color: _colA)),
                          if (rb > 0) Expanded(flex: rb, child: Container(color: _colB)),
                          if (ex > 0) Expanded(flex: ex, child: Container(color: Colors.grey)),
                          if (total == 0) Expanded(child: Container(color: Colors.grey.shade400)),
                        ]),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                  _legend(_colA, '${r[1]}:  ${r[5]} runs (${r[6]} balls)'),
                  const SizedBox(height: 4),
                  _legend(_colB, '${r[2]}:  ${r[7]} runs (${r[8]} balls)'),
                  const SizedBox(height: 4),
                  _legend(Colors.grey, 'Extras:  ${r[9]}'),
                  if (r[10].isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('Ball by ball', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (final t in r[10].split(';'))
                          if (t.isNotEmpty) _ballDot(t),
                      ]),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
    ]);
  }

  Widget _extras(Innings i) {
    Widget kv(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [Expanded(child: Text(k)), Text(v, style: _bold)]),
        );
    var fours = 0, sixes = 0;
    for (final b in i.batters) {
      fours += b.fours;
      sixes += b.sixes;
    }
    return ListView(padding: const EdgeInsets.all(12), children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Extras', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            kv('Wides', '${i.wides}'),
            kv('No balls', '${i.noBalls}'),
            kv('Byes', '${i.byes}'),
            kv('Leg byes', '${i.legByes}'),
            kv('Penalty', '${i.penalty}'),
            const Divider(),
            kv('Total extras', '${i.extras}'),
          ]),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Boundaries', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            kv('Fours', '$fours'),
            kv('Sixes', '$sixes'),
            kv('Runs from boundaries', '${fours * 4 + sixes * 6}'),
            kv('Run rate', i.crr.toStringAsFixed(2)),
          ]),
        ),
      ),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Fall of wickets',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 6),
            if (i.fow.isEmpty) const Text('No wickets'),
            for (final f in i.fow)
              Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(f)),
          ]),
        ),
      ),
    ]);
  }

  Widget _summary() {
    final cs = Theme.of(context).colorScheme;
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
    return ListView(padding: const EdgeInsets.all(12), children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Text('${m.teamA} vs ${m.teamB}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              textAlign: TextAlign.center),
          if (m.tag.isNotEmpty)
            Text(m.tag, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(height: 4),
          Text('${m.ground}  |  ${m.date}  |  ${m.overs} overs', textAlign: TextAlign.center),
          Text('${m.tossWinner} won the toss and chose to ${m.elected.toLowerCase()}',
              style: const TextStyle(fontSize: 12), textAlign: TextAlign.center),
          if (m.finished) ...[
            const SizedBox(height: 8),
            Text(m.result,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                textAlign: TextAlign.center),
          ],
        ]),
      ),
      const SizedBox(height: 8),
      for (final i in m.innings)
        Card(
          child: ListTile(
            title: Text(i.batting, style: _bold),
            subtitle: Text(
                '${i.overs}/${i.maxOvers} ov  |  RR ${i.crr.toStringAsFixed(2)}  |  Extras ${i.extras}'
                '${i.limit > 0 ? '  |  Bowler limit ${i.limit}' : ''}'),
            trailing: Text('${i.runs}/${i.wickets}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          ),
        ),
      if (tb != null)
        Card(
          child: ListTile(
            leading: const Icon(Icons.sports_cricket),
            title: Text('Top batsman: ${tb.name}', style: _bold),
            subtitle: Text('$tbTeam  |  ${tb.runs} (${tb.balls})  4s ${tb.fours}  6s ${tb.sixes}'),
          ),
        ),
      if (tw != null)
        Card(
          child: ListTile(
            leading: const Icon(Icons.sports_baseball_outlined),
            title: Text('Top bowler: ${tw.name}', style: _bold),
            subtitle: Text('$twTeam  |  ${tw.wickets}/${tw.runs} in ${tw.overs} ov'),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final i = m.innings[idx];
    return DefaultTabController(
      length: 6,
      initialIndex: widget.tab,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Match Details'),
          actions: [
            IconButton(
                tooltip: 'Share',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => showShareSheet(context, m)),
            const ThemeButton(),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Batting'),
              Tab(text: 'Bowling'),
              Tab(text: 'Overs'),
              Tab(text: 'Partnerships'),
              Tab(text: 'Extras & FOW'),
              Tab(text: 'Summary'),
            ],
          ),
        ),
        body: Column(children: [
          if (m.innings.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Wrap(spacing: 8, children: [
                for (var k = 0; k < m.innings.length; k++)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text('${m.innings[k].batting} (innings ${k + 1})'),
                    selected: idx == k,
                    onSelected: (_) => setState(() => idx = k),
                  ),
              ]),
            ),
          Expanded(
            child: TabBarView(children: [
              ListView(padding: const EdgeInsets.all(12), children: [_batting(i)]),
              ListView(padding: const EdgeInsets.all(12), children: [_bowling(i)]),
              _overs(i),
              _parts(i),
              _extras(i),
              _summary(),
            ]),
          ),
        ]),
      ),
    );
  }
}

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  String q = '';
  int sortBy = 0;

  Widget _kv(String k, String v) => Container(
        width: 98,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(children: [
          Text(v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          Text(k, style: const TextStyle(fontSize: 11)),
        ]),
      );

  void _detail(PStat p) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            const SizedBox(height: 14),
            const Text('Batting', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _kv('Matches', '${p.matches.length}'),
              _kv('Innings', '${p.inns}'),
              _kv('Runs', '${p.runs}'),
              _kv('Balls', '${p.balls}'),
              _kv('Highest', '${p.hs}'),
              _kv('Average', p.avg.toStringAsFixed(2)),
              _kv('Strike rate', p.sr.toStringAsFixed(1)),
              _kv('Fours', '${p.fours}'),
              _kv('Sixes', '${p.sixes}'),
              _kv('50s', '${p.fifties}'),
              _kv('100s', '${p.hundreds}'),
              _kv('Not outs', '${p.inns - p.outs}'),
            ]),
            const SizedBox(height: 16),
            const Text('Bowling', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              _kv('Overs', oversText(p.bBalls)),
              _kv('Runs', '${p.bRuns}'),
              _kv('Wickets', '${p.wkts}'),
              _kv('Maidens', '${p.maidens}'),
              _kv('Economy', p.econ.toStringAsFixed(2)),
              _kv('Best', p.best),
            ]),
            const SizedBox(height: 10),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final l = Store.i
            .stats()
            .where((p) => p.name.toLowerCase().contains(q.toLowerCase()))
            .toList()
          ..sort((a, b) {
            switch (sortBy) {
              case 1:
                return b.wkts.compareTo(a.wkts);
              case 2:
                return b.avg.compareTo(a.avg);
              case 3:
                return b.sr.compareTo(a.sr);
              default:
                return b.runs.compareTo(a.runs);
            }
          });
        return Scaffold(
          appBar: AppBar(title: const Text('Player Stats'), actions: const [ThemeButton()]),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                onChanged: (v) => setState(() => q = v),
                decoration: const InputDecoration(
                    hintText: 'Search player',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(spacing: 8, children: [
                for (final e in {0: 'Runs', 1: 'Wickets', 2: 'Average', 3: 'Strike rate'}.entries)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(e.value),
                    selected: sortBy == e.key,
                    onSelected: (_) => setState(() => sortBy = e.key),
                  ),
              ]),
            ),
            Expanded(
              child: l.isEmpty
                  ? const Center(child: Text('No player stats yet'))
                  : ListView(children: [
                      for (final p in l)
                        ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.person)),
                          title: Text(p.name),
                          subtitle: Text(
                              'Mat ${p.matches.length}  |  Runs ${p.runs}  |  Wkts ${p.wkts}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _detail(p),
                        ),
                    ]),
            ),
          ]),
        );
      },
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Widget _head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
      );

  Widget _seg<T>(T value, Map<T, String> items, void Function(T) on) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<T>(
            showSelectedIcon: false,
            segments: [for (final e in items.entries) ButtonSegment<T>(value: e.key, label: Text(e.value))],
            selected: {value},
            onSelectionChanged: (v) => on(v.first),
          ),
        ),
      );

  Future<void> _defaults(BuildContext context) async {
    final o = TextEditingController(text: Store.i.defOvers > 0 ? '${Store.i.defOvers}' : '');
    final g = TextEditingController(text: Store.i.defGround);
    final p = TextEditingController(text: '${Store.i.defPlayers}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Match defaults'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: o,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Default overs (empty = ask every time)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: g,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Default ground (optional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: p,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Default players per side', border: OutlineInputBorder()),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      final v = int.tryParse(o.text.trim()) ?? 0;
      final pl = int.tryParse(p.text.trim()) ?? 11;
      Store.i.setDefaults(v >= 1 && v <= 50 ? v : 0, g.text.trim(), pl >= 2 && pl <= 15 ? pl : 11);
    }
    o.dispose();
    g.dispose();
    p.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final st = Store.i;
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(children: [
            _head('APPEARANCE'),
            _seg<int>(st.modeN.value, const {0: 'System', 1: 'Light', 2: 'Dark'}, st.setMode),
            const Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 2), child: Text('Text size')),
            _seg<int>(
                const [0.9, 1.0, 1.15, 1.3].indexOf(st.scaleN.value) < 0
                    ? 1
                    : const [0.9, 1.0, 1.15, 1.3].indexOf(st.scaleN.value),
                const {0: 'Small', 1: 'Normal', 2: 'Large', 3: 'Extra'},
                (i) => st.setScale(const [0.9, 1.0, 1.15, 1.3][i])),
            _head('VOICE & SOUND'),
            SwitchListTile(
              secondary: const Icon(Icons.record_voice_over_outlined),
              title: const Text('Ball-by-ball voice'),
              value: st.voice,
              onChanged: (v) => st.setVoice(v),
            ),
            const Padding(
                padding: EdgeInsets.fromLTRB(16, 6, 16, 2), child: Text('Commentary level')),
            _seg<int>(st.commentary, const {0: 'Every ball', 1: 'Key moments', 2: 'None'},
                st.setCommentary),
            ListTile(
              leading: const Icon(Icons.speed),
              title: const Text('Voice speed'),
              subtitle: Slider(
                value: st.rate,
                min: 0.3,
                max: 0.8,
                divisions: 5,
                label: st.rate.toStringAsFixed(1),
                onChanged: st.voice ? (v) => st.setRate(v) : null,
              ),
              trailing: TextButton(
                  onPressed: st.voice ? () => Voice.say('Four! Beautiful shot!') : null,
                  child: const Text('Test')),
            ),
            ListTile(
              leading: const Icon(Icons.graphic_eq),
              title: const Text('Voice pitch'),
              subtitle: Slider(
                value: st.pitch,
                min: 0.7,
                max: 1.4,
                divisions: 7,
                label: st.pitch.toStringAsFixed(1),
                onChanged: st.voice ? (v) => st.setPitch(v) : null,
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.celebration_outlined),
              title: const Text('Applause sound at match end'),
              value: st.sound,
              onChanged: (v) => st.setBool('sound', v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.vibration),
              title: const Text('Vibration on scoring'),
              value: st.haptic,
              onChanged: (v) => st.setBool('haptic', v),
            ),
            _head('SCORING'),
            SwitchListTile(
              secondary: const Icon(Icons.screen_lock_portrait_outlined),
              title: const Text('Keep screen on while scoring'),
              value: st.keepAwake,
              onChanged: (v) => st.setBool('keepAwake', v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.undo),
              title: const Text('Ask before undo'),
              value: st.confirmUndo,
              onChanged: (v) => st.setBool('confirmUndo', v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.bolt_outlined),
              title: const Text('Free hit after a no-ball'),
              subtitle: const Text('Only a run out is possible on the next ball'),
              value: st.freeHit,
              onChanged: (v) => st.setBool('freeHit', v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.sports_baseball_outlined),
              title: const Text('Bowler over limit on by default'),
              subtitle: const Text('Total overs / 5 per bowler'),
              value: st.overLimit,
              onChanged: (v) => st.setBool('overLimit', v),
            ),
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Match defaults'),
              subtitle: Text(
                  'Overs: ${st.defOvers > 0 ? st.defOvers : 'ask every time'}   Players: ${st.defPlayers}   Ground: ${st.defGround.isEmpty ? '-' : st.defGround}'),
              onTap: () => _defaults(context),
            ),
            _head('DATA'),
            ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: const Text('Copy backup to clipboard'),
              subtitle: Text(
                  '${st.teams.length} teams, ${st.matches.length} matches, ${st.tournaments.length} tournaments'),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: st.exportJson()));
                if (context.mounted) snack(context, 'Backup copied. Paste it in a note to keep it.');
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('Restore from clipboard'),
              subtitle: const Text('Replaces current data with a copied backup'),
              onTap: () async {
                final ok = await confirm(context, 'Restore backup?',
                    'Current teams, matches and tournaments will be replaced.',
                    ok: 'Restore');
                if (!ok) return;
                final d = await Clipboard.getData('text/plain');
                final good = st.importJson(d?.text ?? '');
                if (context.mounted) snack(context, good ? 'Backup restored' : 'Clipboard has no valid backup');
              },
            ),
            ListTile(
              leading: const Icon(Icons.history_toggle_off),
              title: const Text('Delete completed matches'),
              subtitle: const Text('Keeps teams, players and ongoing matches'),
              onTap: () async {
                if (await confirm(context, 'Delete completed matches?', 'This cannot be undone.',
                    ok: 'Delete')) {
                  st.clearHistory();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
              title: const Text('Delete all data'),
              subtitle: const Text('Teams, matches and tournaments'),
              onTap: () async {
                if (await confirm(context, 'Delete all data?', 'This cannot be undone.', ok: 'Delete')) {
                  await st.clearAll();
                }
              },
            ),
            _head('ABOUT'),
            ListTile(
              leading: const Icon(Icons.settings_backup_restore),
              title: const Text('Reset settings to default'),
              onTap: () async {
                if (await confirm(context, 'Reset settings?', 'Your matches and teams are not affected.',
                    ok: 'Reset')) {
                  await st.resetSettings();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('About Scorebook'),
              subtitle: const Text('Version 1.0.0'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'Scorebook',
                applicationVersion: '1.0.0',
                children: const [Text('Offline cricket scoring with ball-by-ball voice, statistics and tournaments.')],
              ),
            ),
            const SizedBox(height: 20),
          ]),
        );
      },
    );
  }
}
