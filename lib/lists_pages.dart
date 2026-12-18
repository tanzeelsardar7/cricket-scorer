import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models.dart';
import 'setup_pages.dart';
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
      status = '${i.batting} need ${i.target - i.runs} from ${m.overs * 6 - i.balls} balls';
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
                child: Text(m.finished ? 'COMPLETED' : 'LIVE',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: m.finished ? cs.onSurfaceVariant : Colors.white)),
              ),
              const Spacer(),
              Text(m.date, style: const TextStyle(fontSize: 12)),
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

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final l = Store.i.matches.where((m) => m.finished).toList().reversed.toList();
        return Scaffold(
          appBar: AppBar(title: const Text('Match History'), actions: const [ThemeButton()]),
          body: l.isEmpty
              ? const Center(child: Text('No completed matches yet'))
              : ListView(padding: const EdgeInsets.all(12), children: [
                  for (final m in l)
                    MatchCard(
                        m: m,
                        onTap: () => go(context, ScorecardPage(m)),
                        onDelete: () => _deleteMatch(context, m)),
                ]),
        );
      },
    );
  }
}

class ScorecardPage extends StatelessWidget {
  final MatchData m;
  const ScorecardPage(this.m, {super.key});

  Widget _head(List<String> h) => Row(children: [
        Expanded(child: Text(h.first, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12))),
        for (final x in h.skip(1)) cell(x, w: x.length > 2 ? 44 : 34, bold: true, size: 12),
      ]);

  Widget _inn(BuildContext context, Innings i) {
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
                    Text(b.out ? b.howOut : 'not out',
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
          if (i.fow.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Fall of wickets: ${i.fow.join(',  ')}', style: const TextStyle(fontSize: 11)),
          ],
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Scorecard'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: cs.primaryContainer, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Text('${m.teamA} vs ${m.teamB}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                  textAlign: TextAlign.center),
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
          for (final i in m.innings) _inn(context, i),
        ],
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
          ..sort((a, b) => b.runs.compareTo(a.runs));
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
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
      );

  Future<void> _defaults(BuildContext context) async {
    final o = TextEditingController(text: Store.i.defOvers > 0 ? '${Store.i.defOvers}' : '');
    final g = TextEditingController(text: Store.i.defGround);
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
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      final v = int.tryParse(o.text.trim()) ?? 0;
      Store.i.setDefaults(v >= 1 && v <= 50 ? v : 0, g.text.trim());
    }
    o.dispose();
    g.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final st = Store.i;
        final dark = Theme.of(context).brightness == Brightness.dark;
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(children: [
            _head('APPEARANCE'),
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text('Dark theme'),
              value: dark,
              onChanged: (v) => st.setDark(v),
            ),
            _head('VOICE & SOUND'),
            SwitchListTile(
              secondary: const Icon(Icons.record_voice_over_outlined),
              title: const Text('Ball-by-ball voice'),
              value: st.voice,
              onChanged: (v) => st.setVoice(v),
            ),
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
              secondary: const Icon(Icons.undo),
              title: const Text('Ask before undo'),
              value: st.confirmUndo,
              onChanged: (v) => st.setBool('confirmUndo', v),
            ),
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Match defaults'),
              subtitle: Text(
                  'Overs: ${st.defOvers > 0 ? st.defOvers : 'ask every time'}   Ground: ${st.defGround.isEmpty ? '-' : st.defGround}'),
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
              leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
              title: const Text('Delete all data'),
              subtitle: const Text('Teams, matches and tournaments'),
              onTap: () async {
                if (await confirm(context, 'Delete all data?', 'This cannot be undone.', ok: 'Delete')) {
                  await st.clearAll();
                }
              },
            ),
            const SizedBox(height: 20),
          ]),
        );
      },
    );
  }
}
