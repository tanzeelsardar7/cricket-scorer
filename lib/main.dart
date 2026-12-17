import 'dart:convert';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

const brand = Color(0xFF0B5A43);
const brand2 = Color(0xFF13805F);
const amber = Color(0xFFF4B03F);
const bgLight = Color(0xFFF2F5F1);
const bgDark = Color(0xFF0A2621);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await store.load();
  runApp(CricketScorer(store: store));
}

class AppStore extends ChangeNotifier {
  late SharedPreferences prefs;
  final Map<String, MatchData> matches = {};
  final Map<String, TeamData> teams = {};
  final Map<String, TournamentData> tournaments = {};
  ThemeMode themeMode = ThemeMode.system;
  bool voice = true, sound = true, vibration = true, keepAwake = true, freeHit = true;
  int defaultOvers = 20;

  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    _decodeMap(prefs.getString('cs_m'), (k, v) => matches[k] = MatchData.fromJson(v));
    _decodeMap(prefs.getString('cs_t'), (k, v) => teams[k] = TeamData.fromJson(v));
    _decodeMap(prefs.getString('cs_tr'), (k, v) => tournaments[k] = TournamentData.fromJson(v));
    final s = jsonDecode(prefs.getString('cs_set') ?? '{}') as Map<String, dynamic>;
    themeMode = switch (s['theme']) { 'light' => ThemeMode.light, 'dark' => ThemeMode.dark, _ => ThemeMode.system };
    voice = s['voice'] ?? true;
    sound = s['sound'] ?? true;
    vibration = s['vib'] ?? true;
    keepAwake = s['awake'] ?? true;
    freeHit = s['fh'] ?? true;
    defaultOvers = s['ovr'] ?? 20;
  }

  void _decodeMap(String? raw, void Function(String, Map<String, dynamic>) put) {
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      m.forEach((k, v) => put(k, Map<String, dynamic>.from(v)));
    } catch (_) {}
  }

  Future<void> save() async {
    await prefs.setString('cs_m', jsonEncode(matches.map((k, v) => MapEntry(k, v.toJson()))));
    await prefs.setString('cs_t', jsonEncode(teams.map((k, v) => MapEntry(k, v.toJson()))));
    await prefs.setString('cs_tr', jsonEncode(tournaments.map((k, v) => MapEntry(k, v.toJson()))));
    await prefs.setString('cs_set', jsonEncode({
      'theme': themeMode.name, 'voice': voice, 'sound': sound, 'vib': vibration,
      'awake': keepAwake, 'fh': freeHit, 'ovr': defaultOvers,
    }));
    notifyListeners();
  }

  String key(String s) => s.trim().toLowerCase();
  void rememberTeam(String name) {
    final k = key(name);
    teams.putIfAbsent(k, () => TeamData(name: name.trim()));
  }

  void rememberPlayer(String team, String player) {
    rememberTeam(team);
    final t = teams[key(team)]!;
    if (!t.players.any((p) => key(p) == key(player)) && player.trim().isNotEmpty) {
      t.players.add(player.trim());
    }
  }

  Map<String, dynamic> backup() => {
    'v': 1,
    'm': matches.map((k, v) => MapEntry(k, v.toJson())),
    't': teams.map((k, v) => MapEntry(k, v.toJson())),
    'r': tournaments.map((k, v) => MapEntry(k, v.toJson())),
  };

  Future<void> restore(Map<String, dynamic> data) async {
    if (data['m'] is! Map) throw const FormatException('Backup is missing match data.');
    matches.clear(); teams.clear(); tournaments.clear();
    _decodeMap(jsonEncode(data['m']), (k, v) => matches[k] = MatchData.fromJson(v));
    _decodeMap(jsonEncode(data['t'] ?? {}), (k, v) => teams[k] = TeamData.fromJson(v));
    _decodeMap(jsonEncode(data['r'] ?? {}), (k, v) => tournaments[k] = TournamentData.fromJson(v));
    await save();
  }
}

class TeamData {
  TeamData({required this.name});
  String name, captain = '';
  bool mine = false;
  List<String> players = [];
  Map<String, dynamic> toJson() => {'name': name, 'captain': captain, 'mine': mine, 'players': players};
  factory TeamData.fromJson(Map<String, dynamic> j) => TeamData(name: j['name'] ?? '')
    ..captain = j['captain'] ?? '' ..mine = j['mine'] ?? false
    ..players = List<String>.from(j['players'] ?? []);
}

class TournamentData {
  TournamentData({required this.id, required this.name, required this.overs});
  String id, name;
  int overs;
  List<String> teamNames = [];
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'overs': overs, 'teams': teamNames};
  factory TournamentData.fromJson(Map<String, dynamic> j) => TournamentData(
    id: j['id'], name: j['name'], overs: j['overs'] ?? 20)..teamNames = List<String>.from(j['teams'] ?? []);
}

class Batter {
  Batter(this.name);
  String name;
  int runs = 0, balls = 0, fours = 0, sixes = 0;
  bool out = false;
  double get sr => balls == 0 ? 0 : runs * 100 / balls;
  Map<String, dynamic> toJson() => {'n': name, 'r': runs, 'b': balls, 'f': fours, 's': sixes, 'o': out};
  factory Batter.fromJson(Map<String, dynamic> j) => Batter(j['n'] ?? '')
    ..runs = j['r'] ?? 0 ..balls = j['b'] ?? 0 ..fours = j['f'] ?? 0
    ..sixes = j['s'] ?? 0 ..out = j['o'] ?? false;
}

class Bowler {
  Bowler(this.name);
  String name;
  int balls = 0, runs = 0, wickets = 0, maidens = 0;
  String get overs => '${balls ~/ 6}.${balls % 6}';
  double get economy => balls == 0 ? 0 : runs * 6 / balls;
  Map<String, dynamic> toJson() => {'n': name, 'b': balls, 'r': runs, 'w': wickets, 'm': maidens};
  factory Bowler.fromJson(Map<String, dynamic> j) => Bowler(j['n'] ?? '')
    ..balls = j['b'] ?? 0 ..runs = j['r'] ?? 0 ..wickets = j['w'] ?? 0 ..maidens = j['m'] ?? 0;
}

class Delivery {
  Delivery({required this.label, required this.runs, required this.legal, required this.kind});
  String label, kind;
  int runs;
  bool legal;
  Map<String, dynamic> toJson() => {'l': label, 'r': runs, 'legal': legal, 'k': kind};
  factory Delivery.fromJson(Map<String, dynamic> j) => Delivery(
    label: j['l'], runs: j['r'], legal: j['legal'], kind: j['k'] ?? 'run');
}

class Innings {
  Innings({required this.battingTeam, required this.battingNames, required this.bowlingNames}) {
    batters = [Batter(battingNames.isNotEmpty ? battingNames[0] : 'Batter 1'),
      Batter(battingNames.length > 1 ? battingNames[1] : 'Batter 2')];
    bowlers = [Bowler(bowlingNames.isNotEmpty ? bowlingNames[0] : 'Bowler 1')];
  }
  int battingTeam, runs = 0, wickets = 0, legalBalls = 0, extras = 0;
  int striker = 0, bowlerIndex = 0;
  int partnershipRuns = 0, partnershipBalls = 0;
  bool freeHit = false;
  List<Batter> batters = [];
  List<Bowler> bowlers = [];
  List<Delivery> deliveries = [];
  List<String> fallOfWickets = [];
  List<String> battingNames = [], bowlingNames = [];
  String get overs => '${legalBalls ~/ 6}.${legalBalls % 6}';
  double get crr => legalBalls == 0 ? 0 : runs * 6 / legalBalls;
  Map<String, dynamic> toJson() => {
    'team': battingTeam, 'r': runs, 'w': wickets, 'balls': legalBalls, 'x': extras,
    'striker': striker, 'bowler': bowlerIndex, 'pr': partnershipRuns, 'pb': partnershipBalls,
    'fh': freeHit, 'bat': batters.map((e) => e.toJson()).toList(),
    'bowl': bowlers.map((e) => e.toJson()).toList(),
    'del': deliveries.map((e) => e.toJson()).toList(), 'fow': fallOfWickets,
  };
  factory Innings.fromJson(Map<String, dynamic> j) {
    final x = Innings(battingTeam: j['team'] ?? 0, battingNames: [], bowlingNames: []);
    x.runs = j['r'] ?? 0; x.wickets = j['w'] ?? 0; x.legalBalls = j['balls'] ?? 0;
    x.extras = j['x'] ?? 0; x.striker = j['striker'] ?? 0; x.bowlerIndex = j['bowler'] ?? 0;
    x.partnershipRuns = j['pr'] ?? 0; x.partnershipBalls = j['pb'] ?? 0; x.freeHit = j['fh'] ?? false;
    x.batters = (j['bat'] as List? ?? []).map((e) => Batter.fromJson(Map<String, dynamic>.from(e))).toList();
    x.bowlers = (j['bowl'] as List? ?? []).map((e) => Bowler.fromJson(Map<String, dynamic>.from(e))).toList();
    x.deliveries = (j['del'] as List? ?? []).map((e) => Delivery.fromJson(Map<String, dynamic>.from(e))).toList();
    x.fallOfWickets = List<String>.from(j['fow'] ?? []);
    if (x.batters.isEmpty) x.batters = [Batter('Batter 1'), Batter('Batter 2')];
    if (x.bowlers.isEmpty) x.bowlers = [Bowler('Bowler 1')];
    return x;
  }
}

class MatchData {
  MatchData({required this.id, required this.teams, required this.overs, required this.ground,
    required this.tossWinner, required this.batFirst, required this.bowlerLimit})
    : innings = [];
  String id, ground, tossWinner, result = '', status = 'live';
  List<String> teams;
  int overs, batFirst, bowlerLimit;
  List<Innings> innings;
  int currentInnings = 0;
  List<Map<String, dynamic>> undoStack = [];
  Map<String, dynamic> toJson() => {
    'id': id, 'teams': teams, 'overs': overs, 'ground': ground, 'toss': tossWinner,
    'batFirst': batFirst, 'limit': bowlerLimit, 'inn': innings.map((e) => e.toJson()).toList(),
    'current': currentInnings, 'status': status, 'result': result,
  };
  factory MatchData.fromJson(Map<String, dynamic> j) => MatchData(
    id: j['id'], teams: List<String>.from(j['teams']), overs: j['overs'] ?? 20,
    ground: j['ground'] ?? '', tossWinner: j['toss'] ?? '', batFirst: j['batFirst'] ?? 0,
    bowlerLimit: j['limit'] ?? 0)
    ..innings = (j['inn'] as List? ?? []).map((e) => Innings.fromJson(Map<String, dynamic>.from(e))).toList()
    ..currentInnings = j['current'] ?? 0 ..status = j['status'] ?? 'live' ..result = j['result'] ?? '';
}

class CricketScorer extends StatelessWidget {
  const CricketScorer({super.key, required this.store});
  final AppStore store;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => MaterialApp(
      debugShowCheckedModeBanner: false, title: 'Cricket Scorer',
      themeMode: store.themeMode,
      theme: _theme(Brightness.light), darkTheme: _theme(Brightness.dark),
      home: HomePage(store: store),
    ),
  );

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: brand2, brightness: b,
      surface: dark ? const Color(0xFF12372F) : Colors.white);
    return ThemeData(
      useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: dark ? bgDark : bgLight,
      fontFamily: 'Roboto', appBarTheme: AppBarTheme(
        backgroundColor: dark ? bgDark : bgLight, foregroundColor: dark ? Colors.white : const Color(0xFF0F1B16),
        centerTitle: true, elevation: 0, titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
          color: dark ? Colors.white : const Color(0xFF0F1B16))),
      cardTheme: CardThemeData(color: scheme.surface, elevation: 0, shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16), side: BorderSide(color: dark ? const Color(0xFF1D473D) : const Color(0xFFE1E9E2)))),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: scheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.outlineVariant)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: scheme.outlineVariant)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
      elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(
        backgroundColor: brand2, foregroundColor: Colors.white, minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)))),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.store});
  final AppStore store;
  @override State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  int tab = 0;
  AppStore get s => widget.store;
  @override Widget build(BuildContext context) {
    final pages = [
      _home(), _matches(), _teams(), _stats(), _settings(),
    ];
    return Scaffold(
      appBar: AppBar(leading: IconButton(icon: const Icon(Icons.menu_rounded), onPressed: _menu),
        title: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.sports_cricket, color: brand2), SizedBox(width: 8), Text('CRICKET SCORER')]),
        actions: [IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: _newMatch)]),
      body: SafeArea(child: AnimatedSwitcher(duration: const Duration(milliseconds: 260), child: pages[tab])),
      bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Matches'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Teams'),
          NavigationDestination(icon: Icon(Icons.leaderboard_outlined), label: 'Stats'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
        ]),
    );
  }

  Widget _home() {
    final live = s.matches.values.where((m) => m.status != 'done').toList()..sort((a,b)=>b.id.compareTo(a.id));
    final done = s.matches.values.where((m) => m.status == 'done').toList()..sort((a,b)=>b.id.compareTo(a.id));
    return ListView(padding: const EdgeInsets.all(14), children: [
      InkWell(onTap: _newMatch, borderRadius: BorderRadius.circular(18), child: Container(
        padding: const EdgeInsets.all(18), decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(colors: [Color(0xFF0A4A2C), Color(0xFF1FAE6B)])),
        child: const Row(children: [CircleAvatar(radius: 30, backgroundColor: Color(0x33FFFFFF),
          child: Icon(Icons.sports_cricket, color: Colors.white, size: 34)), SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Start Match', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
            Text('Set up a match and start scoring', style: TextStyle(color: Colors.white70))]),
          Icon(Icons.arrow_forward_rounded, color: Colors.white)]))),
      const SizedBox(height: 14),
      GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2,
        childAspectRatio: 1.45, crossAxisSpacing: 12, mainAxisSpacing: 12, children: [
          _tile('Resume Match', '${live.length} ongoing', Icons.play_circle_outline, () { setState(()=>tab=1); }),
          _tile('Add Team', '${s.teams.length} saved teams', Icons.groups, () { setState(()=>tab=2); _addTeam(); }),
          _tile('Tournaments', '${s.tournaments.length} tournaments', Icons.emoji_events_outlined, _tournaments),
          _tile('Match History', '${done.length} completed', Icons.history, () { setState(()=>tab=1); }),
        ]),
      const SizedBox(height: 18),
      if (live.isNotEmpty) _section('Ongoing matches', live.take(3).map(_matchTile).toList()),
      if (done.isNotEmpty) _section('Completed matches', done.take(3).map(_matchTile).toList()),
      if (live.isEmpty && done.isEmpty) const _Empty(text: 'No matches yet. Tap Start Match to begin.'),
    ]);
  }

  Widget _matches() {
    final list = s.matches.values.toList()..sort((a,b)=>b.id.compareTo(a.id));
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [const Expanded(child: Text('Match history', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold))),
        IconButton(onPressed: _newMatch, icon: const Icon(Icons.add))]),
      if (list.isEmpty) const _Empty(text: 'Your matches will appear here.'),
      ...list.map(_matchTile),
    ]);
  }

  Widget _teams() => ListView(padding: const EdgeInsets.all(14), children: [
    Row(children: [const Expanded(child: Text('Teams', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold))),
      FilledButton.icon(onPressed: _addTeam, icon: const Icon(Icons.add), label: const Text('Add team'))]),
    if (s.teams.isEmpty) const _Empty(text: 'Add teams and players to reuse them in future matches.'),
    ...s.teams.entries.map((e) => Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.groups)),
      title: Text(e.value.name), subtitle: Text('${e.value.players.length} players • Captain: ${e.value.captain.isEmpty ? 'Not set' : e.value.captain}'),
      trailing: const Icon(Icons.chevron_right), onTap: () => _teamDetail(e.key)))),
  ]);

  Widget _stats() {
    final Map<String, List<int>> stats = {};
    for (final m in s.matches.values) {
      for (final inn in m.innings) {
        for (final p in inn.batters) {
          final a = stats.putIfAbsent(p.name, () => [0,0,0]);
          a[0] += p.runs; a[1] += p.balls; a[2]++;
        }
      }
    }
    final entries = stats.entries.toList()..sort((a,b)=>b.value[0].compareTo(a.value[0]));
    return ListView(padding: const EdgeInsets.all(14), children: [
      const Text('Player statistics', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      if (entries.isEmpty) const _Empty(text: 'Player statistics appear after you score matches.'),
      ...entries.map((e) => Card(child: ListTile(title: Text(e.key), subtitle: Text('${e.value[2]} innings • ${e.value[1]} balls'),
        trailing: Text('${e.value[0]} runs', style: const TextStyle(fontWeight: FontWeight.bold, color: brand2))))),
    ]);
  }

  Widget _settings() => ListView(padding: const EdgeInsets.all(14), children: [
    const Text('Settings', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
    const SizedBox(height: 8),
    Card(child: Column(children: [
      ListTile(title: const Text('Appearance'), subtitle: const Text('Theme preference'),
        trailing: DropdownButton<ThemeMode>(value: s.themeMode, items: const [
          DropdownMenuItem(value: ThemeMode.system, child: Text('System')),
          DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
          DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark'))],
          onChanged: (v) { if (v != null) { s.themeMode=v; s.save(); } })),
      SwitchListTile(title: const Text('Voice announcements'), value: s.voice, onChanged: (v){s.voice=v;s.save();}),
      SwitchListTile(title: const Text('Sounds'), value: s.sound, onChanged: (v){s.sound=v;s.save();}),
      SwitchListTile(title: const Text('Vibration'), value: s.vibration, onChanged: (v){s.vibration=v;s.save();}),
      SwitchListTile(title: const Text('Keep screen on'), subtitle: const Text('Preference saved; platform wake lock can be added separately'),
        value: s.keepAwake, onChanged: (v){s.keepAwake=v;s.save();}),
      SwitchListTile(title: const Text('Free hit after no-ball'), value: s.freeHit, onChanged: (v){s.freeHit=v;s.save();}),
      ListTile(title: const Text('Default overs'), trailing: SizedBox(width: 80, child: TextFormField(
        initialValue: '${s.defaultOvers}', keyboardType: TextInputType.number,
        onFieldSubmitted: (v){final n=int.tryParse(v);if(n!=null&&n>0&&n<=50){s.defaultOvers=n;s.save();}},
        decoration: const InputDecoration(isDense:true))))])),
    const SizedBox(height: 12),
    FilledButton.icon(onPressed: _exportBackup, icon: const Icon(Icons.backup), label: const Text('Export backup')),
    OutlinedButton.icon(onPressed: _importBackup, icon: const Icon(Icons.restore), label: const Text('Restore backup')),
    const Padding(padding: EdgeInsets.all(12), child: Text('Cricket Scorer • Native Flutter edition', textAlign: TextAlign.center)),
  ]);

  Widget _tile(String title, String sub, IconData icon, VoidCallback onTap) => Card(
    child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16), child: Padding(padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Icon(icon, color: brand2, size: 28), Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), Text(sub, style: Theme.of(context).textTheme.bodySmall)]),
      ]))));
  Widget _section(String title, List<Widget> children) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
    ...children]);
  Widget _matchTile(MatchData m) => Card(child: ListTile(
    leading: CircleAvatar(backgroundColor: m.status == 'done' ? amber : brand2, child: Icon(m.status == 'done' ? Icons.emoji_events : Icons.sports_cricket, color: Colors.white)),
    title: Text('${m.teams[0]} vs ${m.teams[1]}', maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(m.innings.isEmpty ? 'Not started' : m.innings.map((i)=>'${m.teams[i.battingTeam]} ${i.runs}/${i.wickets} (${i.overs})').join('  •  ')),
    trailing: const Icon(Icons.chevron_right), onTap: () => _openMatch(m)));

  void _menu() => showModalBottomSheet(context: context, builder: (_) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
    ListTile(leading: const Icon(Icons.sports_cricket), title: const Text('Start Match'), onTap:(){Navigator.pop(context);_newMatch();}),
    ListTile(leading: const Icon(Icons.groups), title: const Text('Teams'), onTap:(){Navigator.pop(context);setState(()=>tab=2);}),
    ListTile(leading: const Icon(Icons.emoji_events), title: const Text('Tournaments'), onTap:(){Navigator.pop(context);_tournaments();}),
    ListTile(leading: const Icon(Icons.history), title: const Text('Match History'), onTap:(){Navigator.pop(context);setState(()=>tab=1);}),
    ListTile(leading: const Icon(Icons.backup), title: const Text('Backup / Restore'), onTap:(){Navigator.pop(context);setState(()=>tab=4);}),
  ])));

  Future<void> _addTeam() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Add team'),
      content: TextField(controller:c, decoration: const InputDecoration(labelText:'Team name')),
      actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Save'))]));
    if (ok==true && c.text.trim().isNotEmpty) { s.rememberTeam(c.text); await s.save(); }
  }

  void _teamDetail(String key) {
    final team=s.teams[key]!;
    showModalBottomSheet(context:context,isScrollControlled:true,builder:(ctx){
      final name=TextEditingController(); final cap=TextEditingController(text:team.captain);
      return StatefulBuilder(builder:(ctx,setS)=>Padding(padding:EdgeInsets.only(left:18,right:18,top:18,bottom:MediaQuery.of(ctx).viewInsets.bottom+18),
        child:Wrap(children:[
          Row(children:[Expanded(child:Text(team.name,style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold))),
            IconButton(onPressed:(){team.mine=!team.mine;setS((){});s.save();},icon:Icon(team.mine?Icons.star:Icons.star_border))]),
          TextField(controller:name,decoration:const InputDecoration(labelText:'Add player')),
          Align(alignment:Alignment.centerRight,child:TextButton(onPressed:(){if(name.text.trim().isNotEmpty){s.rememberPlayer(team.name,name.text);name.clear();setS((){});s.save();}},child:const Text('Add player'))),
          TextField(controller:cap,decoration:const InputDecoration(labelText:'Captain')),
          Align(alignment:Alignment.centerRight,child:TextButton(onPressed:(){team.captain=cap.text.trim();s.save();setS((){});},child:const Text('Save captain'))),
          ...team.players.map((p)=>ListTile(title:Text(p),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:(){team.players.remove(p);s.save();setS((){});}))),
        ])));
    });
  }

  Future<void> _newMatch() async {
    final a=TextEditingController(), b=TextEditingController(), ground=TextEditingController(), overs=TextEditingController(text:'${s.defaultOvers}');
    String toss='A', decision='bat'; int limit=0;
    final result=await showModalBottomSheet<Map<String,dynamic>>(context:context,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,setS)=>Padding(
      padding:EdgeInsets.fromLTRB(18,18,18,MediaQuery.of(ctx).viewInsets.bottom+18),
      child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Text('New match',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),
        const SizedBox(height:14),TextField(controller:a,decoration:const InputDecoration(labelText:'Team 1 / Home')),
        const SizedBox(height:10),TextField(controller:b,decoration:const InputDecoration(labelText:'Team 2 / Away')),
        const SizedBox(height:10),TextField(controller:ground,decoration:const InputDecoration(labelText:'Ground / Venue')),
        const SizedBox(height:10),TextField(controller:overs,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Overs (1–50)')),
        const SizedBox(height:14),const Text('Toss winner',style:TextStyle(fontWeight:FontWeight.bold)),
        SegmentedButton<String>(segments:const [ButtonSegment(value:'A',label:Text('Team 1')),ButtonSegment(value:'B',label:Text('Team 2'))],selected:{toss},onSelectionChanged:(v)=>setS(()=>toss=v.first)),
        const SizedBox(height:10),const Text('Toss winner elected',style:TextStyle(fontWeight:FontWeight.bold)),
        SegmentedButton<String>(segments:const [ButtonSegment(value:'bat',label:Text('Bat')),ButtonSegment(value:'bowl',label:Text('Bowl'))],selected:{decision},onSelectionChanged:(v)=>setS(()=>decision=v.first)),
        const SizedBox(height:10),Text('Bowler limit per innings (0 = unlimited)'),
        DropdownButton<int>(value:limit,items:[0,...List.generate(overs.text.isEmpty?20:(int.tryParse(overs.text)??20), (i)=>i+1)].map((n)=>DropdownMenuItem(value:n,child:Text(n==0?'Unlimited':'$n overs'))).toList(),onChanged:(v)=>setS(()=>limit=v??0)),
        const SizedBox(height:14),FilledButton(onPressed:(){
          final o=int.tryParse(overs.text);
          if(a.text.trim().isEmpty||b.text.trim().isEmpty||ground.text.trim().isEmpty||a.text.trim().toLowerCase()==b.text.trim().toLowerCase()||o==null||o<1||o>50||limit>o){
            ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content:Text('Enter different team names, venue and valid overs.')));return;}
          Navigator.pop(ctx,{'a':a.text.trim(),'b':b.text.trim(),'g':ground.text.trim(),'o':o,'t':toss,'d':decision,'l':limit});
        },child:const Text('Continue to player selection')),
      ]))));
    if(result==null)return;
    final teams=[result['a'] as String,result['b'] as String];
    final tossIndex=result['t']=='A'?0:1;
    final batFirst=result['d']=='bat'?tossIndex:1-tossIndex;
    final teamPlayers=<List<String>>[];
    for(final name in teams){
      s.rememberTeam(name);
      final saved=s.teams[s.key(name)]!.players;
      teamPlayers.add(saved.isNotEmpty?saved:['${name} Player 1','${name} Player 2']);
    }
    final setup=await _pickOpeners(teams,teamPlayers,batFirst);
    if(setup==null)return;
    final id=DateTime.now().millisecondsSinceEpoch.toString();
    final m=MatchData(id:id,teams:teams,overs:result['o'],ground:result['g'],
      tossWinner:teams[tossIndex],batFirst:batFirst,bowlerLimit:result['l']);
    final batting=setup['bat'] as List<String>;
    final bowling=setup['bowl'] as String;
    m.innings.add(Innings(battingTeam:batFirst,battingNames:batting,bowlingNames:[bowling]));
    for(final p in batting)s.rememberPlayer(teams[batFirst],p);
    s.rememberPlayer(teams[1-batFirst],bowling);
    s.matches[id]=m; await s.save(); if(mounted)_openMatch(m);
  }

  Future<Map<String,dynamic>?> _pickOpeners(List<String> teams,List<List<String>> players,int batting) async {
    final p1=TextEditingController(text:players[batting][0]);
    final p2=TextEditingController(text:players[batting].length>1?players[batting][1]:'');
    final bw=TextEditingController(text:players[1-batting][0]);
    return showDialog<Map<String,dynamic>>(context:context,builder:(_)=>AlertDialog(title:const Text('Opening players'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('Batting: ${teams[batting]}'),
        TextField(controller:p1,decoration:const InputDecoration(labelText:'Striker')),
        TextField(controller:p2,decoration:const InputDecoration(labelText:'Non-striker')),
        const SizedBox(height:10),Text('Bowling: ${teams[1-batting]}'),
        TextField(controller:bw,decoration:const InputDecoration(labelText:'Opening bowler')),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
        FilledButton(onPressed:(){if(p1.text.trim().isEmpty||p2.text.trim().isEmpty||bw.text.trim().isEmpty||p1.text.trim()==p2.text.trim())return;
          Navigator.pop(context,{'bat':[p1.text.trim(),p2.text.trim()],'bowl':bw.text.trim()});},child:const Text('Start scoring'))]));
  }

  void _openMatch(MatchData m) => Navigator.push(context,MaterialPageRoute(builder:(_)=>ScorePage(store:s,match:m)));
  Future<void> _tournaments() async {
    final name=TextEditingController(); final o=TextEditingController(text:'${s.defaultOvers}');
    await showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('Create tournament'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:name,decoration:const InputDecoration(labelText:'Tournament name')),
        TextField(controller:o,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Overs per match'))]),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
        FilledButton(onPressed:(){final ov=int.tryParse(o.text)??0;if(name.text.trim().isEmpty||ov<1||ov>50)return;
          final id=DateTime.now().millisecondsSinceEpoch.toString();s.tournaments[id]=TournamentData(id:id,name:name.text.trim(),overs:ov);s.save();Navigator.pop(context);},child:const Text('Create'))]));
    if(mounted)setState(()=>tab=0);
  }

  Future<void> _exportBackup() async {
    final data=utf8.encode(const JsonEncoder.withIndent('  ').convert(s.backup()));
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(data, mimeType: 'application/json', name: 'cricket-scorer-backup.json')],
      text: 'Cricket Scorer backup',
    ));
  }
  Future<void> _importBackup() async {
    final r=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['json'],withData:true);
    if(r==null||r.files.single.bytes==null)return;
    try{await s.restore(jsonDecode(utf8.decode(r.files.single.bytes!)) as Map<String,dynamic>);
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Backup restored.')));
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Invalid backup: $e')));}
  }
}

class ScorePage extends StatefulWidget {
  const ScorePage({super.key,required this.store,required this.match});
  final AppStore store; final MatchData match;
  @override State<ScorePage> createState()=>_ScorePageState();
}
class _ScorePageState extends State<ScorePage> {
  MatchData get m=>widget.match; AppStore get s=>widget.store;
  Innings get i=>m.innings[m.currentInnings];
  bool get second=>m.currentInnings==1;
  @override void initState(){super.initState();_save();}
  Future<void> _save() async {s.matches[m.id]=m;await s.save();}
  void _snapshot(){m.undoStack.add(jsonDecode(jsonEncode(i.toJson())) as Map<String,dynamic>);if(m.undoStack.length>100)m.undoStack.removeAt(0);}
  Future<void> _undo() async {
    if(m.undoStack.isEmpty){_toast('Nothing to undo');return;}
    final last=m.undoStack.removeLast();m.innings[m.currentInnings]=Innings.fromJson(last);await _save();setState((){});
  }
  void _toast(String v)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(v),duration:const Duration(seconds:2)));
  Future<void> _score(String kind,int n) async {
    if(i.wickets>=10||i.legalBalls>=m.overs*6){_toast('Innings is complete');return;}
    _snapshot();
    final striker=i.batters[i.striker]; final bowler=i.bowlers[i.bowlerIndex];
    int teamRuns=0; bool legal=false; int batRuns=0; String label='';
    switch(kind){
      case 'run':
        teamRuns=n;batRuns=n;legal=true;striker.runs+=n;striker.balls++;bowler.runs+=n;bowler.balls++;
        if(n==4)striker.fours++;if(n==6)striker.sixes++;label='$n';break;
      case 'wide':
        teamRuns=n+1;i.extras+=n+1;bowler.runs+=n+1;label=n==0?'Wd':'Wd+$n';break;
      case 'noball':
        teamRuns=n+1;batRuns=n;striker.runs+=n;striker.balls++;bowler.runs+=n+1;i.extras++;
        if(n==4)striker.fours++;if(n==6)striker.sixes++;label=n==0?'Nb':'Nb+$n';break;
      case 'bye': case 'legbye':
        teamRuns=n;i.extras+=n;striker.balls++;bowler.balls++;legal=true;label='${kind=='bye'?'B':'Lb'}$n';break;
      case 'penalty':
        teamRuns=n;i.extras+=n;label='P$n';break;
    }
    i.runs+=teamRuns;i.partnershipRuns+=teamRuns;i.partnershipBalls+=legal?1:0;
    if(legal){i.legalBalls++;if(i.legalBalls%6==0){if(i.deliveries.where((d)=>d.legal).length>=6){}}}
    i.deliveries.add(Delivery(label:label,runs:teamRuns,legal:legal,kind:kind));
    if(kind=='noball'&&s.freeHit)i.freeHit=true;
    if(kind!='noball'&&kind!='wide'&&i.freeHit)i.freeHit=false;
    if(legal&&n.isOdd || (kind=='wide'||kind=='noball')&&n.isOdd)i.striker=1-i.striker;
    if(i.legalBalls>0&&i.legalBalls%6==0){i.striker=1-i.striker;await _chooseBowler();}
    if(second&&i.runs>m.innings[0].runs){_finish();return;}
    if(i.wickets>=10||i.legalBalls>=m.overs*6){_endInnings();return;}
    await _save();setState((){});
  }

  Future<void> _wicket() async {
    final types=i.freeHit?['Run out']:['Bowled','Caught','LBW','Run out','Stumped','Hit wicket','Retired hurt'];
    String type=types.first; int batRuns=0; bool runOut=false;
    final ok=await showDialog<bool>(context:context,builder:(_)=>StatefulBuilder(builder:(ctx,ss)=>AlertDialog(
      title:const Text('Wicket details'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButtonFormField<String>(value:type,items:types.map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v)=>ss(()=>type=v??type)),
        const SizedBox(height:8),const Text('Runs completed before wicket'),
        Wrap(spacing:8,children:[0,1,2,3].map((v)=>ChoiceChip(label:Text('$v'),selected:batRuns==v,onSelected:(_)=>ss(()=>batRuns=v))).toList()),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm wicket'))])));
    if(ok!=true)return;
    if(i.freeHit&&type!='Run out'){_toast('Only run out is allowed on a free hit');return;}
    _snapshot();
    final dismissed=i.batters[i.striker];dismissed.out=true;
    final bw=i.bowlers[i.bowlerIndex];
    i.runs+=batRuns;i.partnershipRuns+=batRuns;i.legalBalls++;i.partnershipBalls++;
    dismissed.runs+=batRuns;dismissed.balls++;bw.runs+=batRuns;bw.balls+=1;
    if(type!='Run out'&&type!='Retired hurt')bw.wickets++;
    i.wickets++;i.extras+=0;i.fallOfWickets.add('${i.runs}/$i.wickets • ${i.overs} ov • ${dismissed.name}');
    i.deliveries.add(Delivery(label:batRuns==0?'W':'W+$batRuns',runs:batRuns,legal:true,kind:'wicket'));
    i.partnershipRuns=0;i.partnershipBalls=0;i.freeHit=false;
    if(batRuns.isOdd)i.striker=1-i.striker;
    if(i.wickets>=10||i.legalBalls>=m.overs*6){_endInnings();return;}
    await _newBatter();await _save();setState((){});
  }
  Future<void> _newBatter() async {
    final c=TextEditingController();
    final name=await showDialog<String>(context:context,builder:(_)=>AlertDialog(title:const Text('Next batter'),
      content:TextField(controller:c,autofocus:true,decoration:const InputDecoration(labelText:'Batsman name')),
      actions:[FilledButton(onPressed:()=>Navigator.pop(context,c.text.trim()),child:const Text('Add batsman'))]));
    if(name==null||name.isEmpty)return;
    s.rememberPlayer(m.teams[i.battingTeam],name);i.batters.add(Batter(name));i.striker=i.batters.length-1;
  }
  Future<void> _chooseBowler() async {
    final limit=m.bowlerLimit*6;
    final available=i.bowlers.where((b)=>b.name!=i.bowlers[i.bowlerIndex].name && (limit==0||b.balls<limit)).toList();
    final c=TextEditingController();
    final name=await showDialog<String>(context:context,builder:(_)=>AlertDialog(title:const Text('Over complete • Next bowler'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        ...available.map((b)=>ListTile(title:Text(b.name),subtitle:Text('${b.overs} overs • ${b.runs} runs • ${b.wickets} wickets'),
          onTap:()=>Navigator.pop(context,b.name))),
        TextField(controller:c,decoration:const InputDecoration(labelText:'Or enter a new bowler')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(context,c.text.trim().isEmpty?null:c.text.trim()),child:const Text('Select'))]));
    if(name==null||name.isEmpty)return;
    var idx=i.bowlers.indexWhere((b)=>b.name.toLowerCase()==name.toLowerCase());
    if(idx<0){i.bowlers.add(Bowler(name));idx=i.bowlers.length-1;}
    i.bowlerIndex=idx;s.rememberPlayer(m.teams[1-i.battingTeam],name);
  }
  Future<void> _endInnings() async {
    if(m.currentInnings==0){
      final proceed=await showDialog<bool>(context:context,builder:(_)=>AlertDialog(
        title:const Text('Innings complete'),content:Text('${m.teams[i.battingTeam]} scored ${i.runs}/${i.wickets}. Start the second innings?'),
        actions:[FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Start second innings'))]));
      if(proceed!=true){await _save();return;}
      final next=1-i.battingTeam;final team=s.teams[s.key(m.teams[next])];
      final bat=team?.players.isNotEmpty==true?team!.players:['${m.teams[next]} Player 1','${m.teams[next]} Player 2'];
      final bowlingPlayers = s.teams[s.key(m.teams[i.battingTeam])]?.players ?? <String>[];
      final bowl = bowlingPlayers.isNotEmpty ? bowlingPlayers.first : 'Bowler';
      final picked=await _pickSecond(bat,bowl);if(picked==null)return;
      m.innings.add(Innings(battingTeam:next,battingNames:picked['bat'],bowlingNames:[picked['bowl']]));
      m.currentInnings=1;await _save();setState((){});
    }else{_finish();}
  }
  Future<Map<String,dynamic>?> _pickSecond(List<String> players,String bowler) async {
    final a=TextEditingController(text:players.first),b=TextEditingController(text:players.length>1?players[1]:'Batter 2'),w=TextEditingController(text:bowler);
    return showDialog<Map<String,dynamic>>(context:context,builder:(_)=>AlertDialog(title:const Text('Second innings players'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:a,decoration:const InputDecoration(labelText:'Striker')),
        TextField(controller:b,decoration:const InputDecoration(labelText:'Non-striker')),TextField(controller:w,decoration:const InputDecoration(labelText:'Bowler'))]),
      actions:[FilledButton(onPressed:()=>Navigator.pop(context,{'bat':[a.text,b.text],'bowl':w.text}),child:const Text('Start innings'))]));
  }
  Future<void> _finish() async {
    if(m.innings.length<2){await _endInnings();return;}
    final a=m.innings[0],b=m.innings[1];final diff=(a.runs-b.runs).abs();
    m.result=b.runs>a.runs?'${m.teams[b.battingTeam]} won by ${10-b.wickets} wickets':
      b.runs<a.runs?'${m.teams[a.battingTeam]} won by $diff runs':'Match tied';
    m.status='done';await _save();if(mounted)showDialog(context:context,builder:(_)=>AlertDialog(
      title:const Text('Match complete'),content:Text(m.result),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Close')),
        FilledButton(onPressed:(){Navigator.pop(context);_sharePdf();},child:const Text('Share scorecard PDF'))]));
    setState((){});
  }

  @override Widget build(BuildContext context) {
    final target=second?m.innings[0].runs+1:0;
    final left=max(0,m.overs*6-i.legalBalls);
    final need=second?max(0,target-i.runs):0;
    final bowler=i.bowlers[i.bowlerIndex];
    return Scaffold(
      appBar:AppBar(title:Text('${m.teams[0]} vs ${m.teams[1]}',maxLines:1,overflow:TextOverflow.ellipsis),
        leading:IconButton(icon:const Icon(Icons.arrow_back),onPressed:()=>Navigator.pop(context)),
        actions:[IconButton(onPressed:_undo,icon:const Icon(Icons.undo)),PopupMenuButton<String>(
          onSelected:(v){if(v=='edit')_editPlayers();if(v=='pdf')_sharePdf();if(v=='history')_showBallHistory();},
          itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Change striker / players')),
            PopupMenuItem(value:'history',child:Text('Ball history')),PopupMenuItem(value:'pdf',child:Text('Share scorecard PDF'))])]),
      body:SafeArea(child:ListView(padding:const EdgeInsets.fromLTRB(10,4,10,18),children:[
        _scoreHeader(target,need,left),
        Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[
          Row(children:[const Expanded(child:Text('BATSMEN',style:TextStyle(fontWeight:FontWeight.bold))),
            TextButton(onPressed:()=>setState(()=>i.striker=1-i.striker),child:const Text('⇄ Swap'))]),
          const _TableHeader(['Batsman','R','B','4s','6s','SR']),
          ...i.batters.where((p)=>p.balls>0||p.runs>0||!p.out).map((p){
            final active=i.batters.indexOf(p)==i.striker;
            return InkWell(onTap:()=>setState(()=>i.striker=i.batters.indexOf(p)),child:Container(
              color:active?amber.withOpacity(.22):null,padding:const EdgeInsets.symmetric(vertical:9,horizontal:3),
              child:Row(children:[Expanded(flex:4,child:Text('${active?'● ':''}${p.name}${p.out?' (out)':''}',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600))),
                _cell('${p.runs}'),_cell('${p.balls}'),_cell('${p.fours}'),_cell('${p.sixes}'),_cell(p.sr.toStringAsFixed(1))])));
          }),
        ]))),
        Card(child:Padding(padding:const EdgeInsets.all(8),child:Column(children:[
          Row(children:[const Expanded(child:Text('BOWLING',style:TextStyle(fontWeight:FontWeight.bold))),
            TextButton(onPressed:_chooseBowler,child:const Text('Change bowler'))]),
          const _TableHeader(['Bowler','O','M','R','W','ER']),
          ...i.bowlers.map((b)=>Row(children:[Expanded(flex:4,child:Text(b.name,maxLines:1,overflow:TextOverflow.ellipsis)),
            _cell(b.overs),_cell('${b.maidens}'),_cell('${b.runs}'),_cell('${b.wickets}'),_cell(b.economy.toStringAsFixed(1))])),
        ]))),
        Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[const Text('THIS OVER',style:TextStyle(fontWeight:FontWeight.bold)),const Spacer(),
            Text('${i.deliveries.where((d)=>d.legal).length%6}/6')]),
          Wrap(spacing:6,children:i.deliveries.reversed.take(6).toList().reversed.map((d)=>Chip(
            label:Text(d.label),backgroundColor:d.kind=='wicket'?Colors.red.shade100:d.runs>=4?Colors.green.shade100:null)).toList()),
        ]))),
        const SizedBox(height:8),
        _runButtons(),
        const SizedBox(height:8),
        Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
          _extra('Wide',Icons.arrow_forward,()=>_chooseExtra('wide',[0,1,2,3,4])),
          _extra('No ball',Icons.block,()=>_chooseExtra('noball',[0,1,2,3,4,6])),
          _extra('Bye',Icons.directions_run,()=>_chooseExtra('bye',[1,2,3,4])),
          _extra('Leg bye',Icons.directions_run,()=>_chooseExtra('legbye',[1,2,3,4])),
        ]),
        const SizedBox(height:8),
        FilledButton.icon(style:FilledButton.styleFrom(backgroundColor:const Color(0xFFD64545),minimumSize:const Size.fromHeight(50)),
          onPressed:_wicket,icon:const Icon(Icons.sports_cricket),label:const Text('OUT  •  WICKET')),
        const SizedBox(height:8),
        OutlinedButton.icon(onPressed:()=>_chooseExtra('penalty',List.generate(10,(x)=>x+1)),icon:const Icon(Icons.add),label:const Text('Penalty runs')),
        if(i.fallOfWickets.isNotEmpty) ExpansionTile(title:const Text('Fall of wickets'),children:i.fallOfWickets.map((x)=>ListTile(dense:true,title:Text(x))).toList()),
      ]))),
    );
  }

  Widget _scoreHeader(int target,int need,int left) => Container(
    padding:const EdgeInsets.all(14),decoration:BoxDecoration(
      borderRadius:BorderRadius.circular(16),gradient:const LinearGradient(colors:[Color(0xFF0A4C39),Color(0xFF12805F)])),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[Expanded(child:Text(m.teams[i.battingTeam],style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:17))),
        Text(second?'2ND INNINGS':'1ST INNINGS',style:const TextStyle(color:Colors.white70,fontSize:11))]),
      const SizedBox(height:5),Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
        Text('${i.runs}/${i.wickets}',style:const TextStyle(color:Colors.white,fontSize:40,fontWeight:FontWeight.w800)),
        const SizedBox(width:10),Padding(padding:const EdgeInsets.only(bottom:7),child:Text('${i.overs} / ${m.overs} ov',style:const TextStyle(color:Colors.white,fontSize:15))),
        const Spacer(),if(second)Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
          Text('TARGET $target',style:const TextStyle(color:Colors.white70,fontSize:11)),
          Text('Need $need off $left',style:const TextStyle(color:Color(0xFFFFD98A),fontWeight:FontWeight.bold))]),
      ]),
      const Divider(color:Colors.white24),
      Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[
        _metric('CRR',i.crr.toStringAsFixed(2)),
        if(second)_metric('RRR',left==0?'-':(need*6/left).toStringAsFixed(2)),
        _metric('EXTRAS','${i.extras}'),
        _metric('P’SHIP','${i.partnershipRuns} (${i.partnershipBalls})'),
        if(!second)_metric('BALLS LEFT','$left'),
      ]),
      if(i.freeHit)const Padding(padding:EdgeInsets.only(top:7),child:Text('FREE HIT',style:TextStyle(color:Color(0xFFFFD98A),fontWeight:FontWeight.bold))),
    ]));

  Widget _metric(String a,String b)=>Column(children:[
    Text(a,style:const TextStyle(color:Colors.white70,fontSize:9,fontWeight:FontWeight.w600)),
    Text(b,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold,fontSize:12)),
  ]);
  Widget _cell(String v)=>Expanded(flex:1,child:Text(v,textAlign:TextAlign.center,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w600)));
  Widget _runButtons()=>Column(children:[
    Row(children: [for (final n in [0,1,2,3]) Expanded(
      child: Padding(padding: const EdgeInsets.all(3), child: _runButton(n)))]),
    Row(children: [
      for (final n in [4,6]) Expanded(
        child: Padding(padding: const EdgeInsets.all(3), child: _runButton(n, highlight:true))),
      Expanded(child: Padding(padding: const EdgeInsets.all(3), child: OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(58)),
        onPressed: _customRuns, child: const Text('CUSTOM')))),
    ]),
  ]);
  Widget _runButton(int n,{bool highlight=false})=>FilledButton(
    style:FilledButton.styleFrom(backgroundColor:highlight?(n==4?const Color(0xFF1FA971):const Color(0xFF7C4DDB)):Theme.of(context).colorScheme.surface,
      foregroundColor:highlight?Colors.white:Theme.of(context).colorScheme.onSurface,
      side:highlight?BorderSide.none:BorderSide(color:Theme.of(context).colorScheme.outlineVariant),
      minimumSize:const Size.fromHeight(58),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(12))),
    onPressed:()=>_score('run',n),child:Text('$n',style:const TextStyle(fontSize:21,fontWeight:FontWeight.bold)));
  Widget _extra(String label,IconData icon,VoidCallback tap)=>Column(children:[
    InkWell(onTap:tap,borderRadius:BorderRadius.circular(40),child:CircleAvatar(radius:25,backgroundColor:amber,child:Icon(icon,color:const Color(0xFF3A2600)))),
    const SizedBox(height:4),Text(label,style:const TextStyle(fontSize:11,fontWeight:FontWeight.w600)),
  ]);
  Future<void> _chooseExtra(String kind,List<int> values) async {
    int v=values.first;
    final chosen=await showDialog<int>(context:context,builder:(_)=>AlertDialog(title:Text(switch(kind){
      'wide'=>'Wide • additional runs','noball'=>'No ball • bat runs','bye'=>'Byes','legbye'=>'Leg byes',_=>'Penalty runs'}),
      content:Wrap(spacing:8,runSpacing:8,children:values.map((n)=>ChoiceChip(label:Text('$n'),selected:v==n,onSelected:(_){v=n;Navigator.pop(context,n);})).toList()),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel'))]));
    if(chosen!=null)await _score(kind,chosen);
  }
  Future<void> _customRuns() async {
    final c=TextEditingController(text:'0');String kind='run';
    final r=await showDialog<Map<String,dynamic>>(context:context,builder:(_)=>StatefulBuilder(builder:(ctx,ss)=>AlertDialog(title:const Text('Custom runs'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        SegmentedButton<String>(segments:const [ButtonSegment(value:'run',label:Text('Off bat')),ButtonSegment(value:'penalty',label:Text('Penalty'))],
          selected:{kind},onSelectionChanged:(v)=>ss(()=>kind=v.first)),
        TextField(controller:c,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Runs')),
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
        FilledButton(onPressed:(){final n=int.tryParse(c.text);if(n!=null&&n>=0&&n<=99&&(kind!='penalty'||n>0))Navigator.pop(ctx,{'n':n,'k':kind});},child:const Text('Add'))])));
    if(r!=null)await _score(r['k'],r['n']);
  }
  Future<void> _editPlayers() async {
    final c=TextEditingController(text:i.batters[i.striker].name);
    final n=await showDialog<String>(context:context,builder:(_)=>AlertDialog(title:const Text('Edit striker name'),
      content:TextField(controller:c,decoration:const InputDecoration(labelText:'Batsman')),
      actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(context,c.text.trim()),child:const Text('Save'))]));
    if(n!=null&&n.isNotEmpty){i.batters[i.striker].name=n;await _save();setState((){});}
  }
  void _showBallHistory()=>showModalBottomSheet(context:context,builder:(_)=>ListView(
    padding:const EdgeInsets.all(14),children:[const Text('Ball history',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      ...i.deliveries.asMap().entries.toList().reversed.map((e)=>ListTile(dense:true,leading:Text('${e.key+1}'),title:Text(e.value.label),trailing:Text('+${e.value.runs}')))]));
  Future<void> _sharePdf() async {
    final doc=pw.Document();
    doc.addPage(pw.MultiPage(pageFormat:PdfPageFormat.a4,build:(ctx)=>[
      pw.Text('CRICKET SCORECARD',style:pw.TextStyle(fontSize:22,fontWeight:pw.FontWeight.bold)),
      pw.SizedBox(height:8),pw.Text('${m.teams[0]} vs ${m.teams[1]}'),
      pw.Text('Ground: ${m.ground} • Overs: ${m.overs}'),
      pw.SizedBox(height:12),pw.Text(m.result.isEmpty?'Match in progress':m.result),
      ...m.innings.asMap().entries.map((e){
        final inn=e.value;
        return pw.Column(crossAxisAlignment:pw.CrossAxisAlignment.start,children:[
          pw.SizedBox(height:14),pw.Text('${m.teams[inn.battingTeam]}  ${inn.runs}/${inn.wickets} (${inn.overs} overs)',
            style:pw.TextStyle(fontSize:16,fontWeight:pw.FontWeight.bold)),
          pw.Table.fromTextArray(headers:['Batter','R','B','4s','6s','SR'],data:inn.batters.map((p)=>[
            p.name,'${p.runs}','${p.balls}','${p.fours}','${p.sixes}',p.sr.toStringAsFixed(1)]).toList()),
          pw.SizedBox(height:8),
          pw.Table.fromTextArray(headers:['Bowler','O','R','W','Econ'],data:inn.bowlers.map((b)=>[
            b.name,b.overs,'${b.runs}','${b.wickets}',b.economy.toStringAsFixed(1)]).toList()),
        ]);
      }),
    ]));
    await Printing.sharePdf(bytes:await doc.save(),filename:'${m.teams[0]}_vs_${m.teams[1]}_scorecard.pdf');
  }
}

class _TableHeader extends StatelessWidget {
  const _TableHeader(this.labels);final List<String> labels;
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Row(children:[
    for(var x=0;x<labels.length;x++)Expanded(flex:x==0?4:1,child:Text(labels[x],
      textAlign:x==0?TextAlign.left:TextAlign.center,style:TextStyle(fontSize:10,color:Theme.of(context).colorScheme.onSurfaceVariant,fontWeight:FontWeight.w600))),
  ]));
}
class _Empty extends StatelessWidget {
  const _Empty({required this.text});final String text;
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.symmetric(vertical:30,horizontal:18),
    child:Column(children:[Icon(Icons.sports_cricket,size:42,color:Theme.of(context).colorScheme.onSurfaceVariant),
      const SizedBox(height:10),Text(text,textAlign:TextAlign.center,style:Theme.of(context).textTheme.bodyMedium)]));
}
