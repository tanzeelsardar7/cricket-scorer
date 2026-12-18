import 'package:flutter/material.dart';
import 'models.dart';
import 'setup_pages.dart';
import 'store.dart';
import 'ui.dart';

class TeamsPage extends StatelessWidget {
  const TeamsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final l = Store.i.teams;
        return Scaffold(
          appBar: AppBar(title: const Text('Teams'), actions: const [ThemeButton()]),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => go(context, const TeamEditPage()),
            icon: const Icon(Icons.group_add),
            label: const Text('Add Team'),
          ),
          body: l.isEmpty
              ? const Center(child: Text('No teams yet. Tap Add Team.'))
              : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
                  for (final t in l)
                    Card(
                      child: ListTile(
                        onTap: () => go(context, TeamEditPage(team: t)),
                        leading: const CircleAvatar(child: Icon(Icons.shield_outlined)),
                        title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('Captain: ${t.captain.isEmpty ? '-' : t.captain}  |  ${t.players.length} players'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirm(context, 'Delete team?', t.name, ok: 'Delete')) {
                              Store.i.teams.remove(t);
                              Store.i.saveTeams();
                            }
                          },
                        ),
                      ),
                    ),
                ]),
        );
      },
    );
  }
}

class TeamEditPage extends StatefulWidget {
  final Team? team;
  const TeamEditPage({super.key, this.team});
  @override
  State<TeamEditPage> createState() => _TeamEditPageState();
}

class _TeamEditPageState extends State<TeamEditPage> {
  late final name = TextEditingController(text: widget.team?.name ?? '');
  late final captain = TextEditingController(text: widget.team?.captain ?? '');
  final player = TextEditingController();
  late List<String> players = List<String>.from(widget.team?.players ?? []);

  @override
  void dispose() {
    name.dispose();
    captain.dispose();
    player.dispose();
    super.dispose();
  }

  void _addPlayer() {
    final p = player.text.trim();
    if (p.isEmpty) return;
    if (players.any((x) => x.toLowerCase() == p.toLowerCase())) {
      snack(context, 'Player already added');
      return;
    }
    setState(() {
      players.add(p);
      player.clear();
    });
  }

  void _save() {
    final n = name.text.trim(), c = captain.text.trim();
    if (n.isEmpty) {
      snack(context, 'Enter the team name');
      return;
    }
    if (c.isEmpty) {
      snack(context, 'Enter the captain name');
      return;
    }
    final dup = Store.i.teams
        .any((t) => t != widget.team && t.name.toLowerCase() == n.toLowerCase());
    if (dup) {
      snack(context, 'A team with this name already exists');
      return;
    }
    if (!players.any((x) => x.toLowerCase() == c.toLowerCase())) players.insert(0, c);
    if (widget.team == null) {
      Store.i.teams.add(Team(n, c, players));
    } else {
      widget.team!
        ..name = n
        ..captain = c
        ..players = players;
    }
    Store.i.saveTeams();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.team == null ? 'Add Team' : 'Edit Team'),
          actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Team name',
                prefixIcon: Icon(Icons.shield_outlined),
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: captain,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Captain (one per team)',
                prefixIcon: Icon(Icons.star_outline),
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 18),
          const Text('Players', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: player,
                textCapitalization: TextCapitalization.words,
                onSubmitted: (_) => _addPlayer(),
                decoration: const InputDecoration(
                    labelText: 'Player name', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(onPressed: _addPlayer, icon: const Icon(Icons.add)),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (final p in players)
              InputChip(
                label: Text(p),
                avatar: p.toLowerCase() == captain.text.trim().toLowerCase()
                    ? const Icon(Icons.star, size: 16)
                    : null,
                onDeleted: () => setState(() => players.remove(p)),
              ),
          ]),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _save,
            child: const Padding(padding: EdgeInsets.all(12), child: Text('Save Team')),
          ),
        ],
      ),
    );
  }
}

class TournamentsPage extends StatelessWidget {
  const TournamentsPage({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final l = Store.i.tournaments;
        return Scaffold(
          appBar: AppBar(title: const Text('Tournaments'), actions: const [ThemeButton()]),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => go(context, const TournamentCreatePage()),
            icon: const Icon(Icons.add),
            label: const Text('New Tournament'),
          ),
          body: l.isEmpty
              ? const Center(child: Text('No tournaments yet'))
              : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
                  for (final t in l)
                    Card(
                      child: ListTile(
                        onTap: () => go(context, TournamentPage(t)),
                        leading: const CircleAvatar(child: Icon(Icons.emoji_events_outlined)),
                        title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${t.teams.length} teams  |  ${t.fixtures.length} matches  |  ${t.overs} overs'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (await confirm(context, 'Delete tournament?', t.name, ok: 'Delete')) {
                              Store.i.tournaments.remove(t);
                              Store.i.saveTournaments();
                            }
                          },
                        ),
                      ),
                    ),
                ]),
        );
      },
    );
  }
}

class TournamentCreatePage extends StatefulWidget {
  const TournamentCreatePage({super.key});
  @override
  State<TournamentCreatePage> createState() => _TournamentCreatePageState();
}

class _TournamentCreatePageState extends State<TournamentCreatePage> {
  final name = TextEditingController();
  final overs = TextEditingController(text: '20');
  final sel = <String>{};

  @override
  void dispose() {
    name.dispose();
    overs.dispose();
    super.dispose();
  }

  void _create() {
    final n = name.text.trim();
    final o = int.tryParse(overs.text.trim());
    if (n.isEmpty) {
      snack(context, 'Enter the tournament name');
      return;
    }
    if (o == null || o < 1 || o > 50) {
      snack(context, 'Overs must be between 1 and 50');
      return;
    }
    if (sel.length < 2) {
      snack(context, 'Select at least 2 teams');
      return;
    }
    final teams = sel.toList();
    final fx = <Fixture>[];
    for (var i = 0; i < teams.length; i++) {
      for (var j = i + 1; j < teams.length; j++) {
        fx.add(Fixture(teams[i], teams[j]));
      }
    }
    Store.i.tournaments
        .add(Tournament(DateTime.now().millisecondsSinceEpoch.toString(), n, o, teams, fx));
    Store.i.saveTournaments();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final teams = Store.i.teams;
    return Scaffold(
      appBar: AppBar(title: const Text('New Tournament'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Tournament name',
                prefixIcon: Icon(Icons.emoji_events_outlined),
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: overs,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Overs per match (1 - 50)',
                prefixIcon: Icon(Icons.timer_outlined),
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 18),
          const Text('Select teams (league: everyone plays everyone)',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (teams.isEmpty)
            const Text('Add teams first from the Add Team option.')
          else
            Wrap(spacing: 8, children: [
              for (final t in teams)
                FilterChip(showCheckmark: false, 
                  label: Text(t.name),
                  selected: sel.contains(t.name),
                  onSelected: (v) => setState(() => v ? sel.add(t.name) : sel.remove(t.name)),
                ),
            ]),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _create,
            child: const Padding(padding: EdgeInsets.all(12), child: Text('Create Tournament')),
          ),
        ],
      ),
    );
  }
}

class TournamentPage extends StatelessWidget {
  final Tournament t;
  const TournamentPage(this.t, {super.key});

  MatchData? _match(String? id) {
    if (id == null) return null;
    for (final m in Store.i.matches) {
      if (m.id == id) return m;
    }
    return null;
  }

  Widget _points() {
    final pts = {for (final n in t.teams) n: [0, 0, 0, 0, 0]}; // P W L T Pts
    for (final f in t.fixtures) {
      final m = _match(f.matchId);
      if (m == null || !m.finished) continue;
      final a = pts[f.a]!, b = pts[f.b]!;
      a[0]++;
      b[0]++;
      if (m.winner.isEmpty) {
        a[3]++;
        b[3]++;
        a[4]++;
        b[4]++;
      } else if (m.winner == f.a) {
        a[1]++;
        a[4] += 2;
        b[2]++;
      } else {
        b[1]++;
        b[4] += 2;
        a[2]++;
      }
    }
    final rows = pts.entries.toList()..sort((x, y) => y.value[4].compareTo(x.value[4]));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      scrollDirection: Axis.horizontal,
      child: SingleChildScrollView(
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Team')),
            DataColumn(label: Text('P'), numeric: true),
            DataColumn(label: Text('W'), numeric: true),
            DataColumn(label: Text('L'), numeric: true),
            DataColumn(label: Text('T'), numeric: true),
            DataColumn(label: Text('Pts'), numeric: true),
          ],
          rows: [
            for (final r in rows)
              DataRow(cells: [
                DataCell(Text(r.key)),
                for (final v in r.value) DataCell(Text('$v')),
              ]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(t.name),
            actions: const [ThemeButton()],
            bottom: const TabBar(tabs: [Tab(text: 'Fixtures'), Tab(text: 'Points')]),
          ),
          body: TabBarView(children: [
            ListView(padding: const EdgeInsets.all(12), children: [
              for (int i = 0; i < t.fixtures.length; i++)
                Builder(builder: (context) {
                  final f = t.fixtures[i];
                  final m = _match(f.matchId);
                  final status = m == null
                      ? 'Not played - tap to start'
                      : (m.finished ? m.result : 'In progress - tap to continue');
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${i + 1}')),
                      title: Text('${f.a} vs ${f.b}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(status),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        if (m == null) {
                          go(
                              context,
                              StartMatchPage(
                                  teamA: f.a,
                                  teamB: f.b,
                                  overs: t.overs,
                                  tournament: t,
                                  fixtureIndex: i));
                        } else {
                          openMatch(context, m);
                        }
                      },
                    ),
                  );
                }),
            ]),
            _points(),
          ]),
        ),
      ),
    );
  }
}
