import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

class PStat {
  String name;
  Set<String> matches = {};
  int inns = 0, outs = 0, runs = 0, balls = 0, fours = 0, sixes = 0, hs = 0, fifties = 0, hundreds = 0;
  int bBalls = 0, bRuns = 0, wkts = 0, maidens = 0, bestW = 0, bestR = 9999;
  PStat(this.name);
  double get sr => balls == 0 ? 0 : runs * 100 / balls;
  double get avg => outs == 0 ? runs.toDouble() : runs / outs;
  double get econ => bBalls == 0 ? 0 : bRuns * 6 / bBalls;
  String get best => bestR == 9999 ? '-' : '$bestW/$bestR';
}

class Store extends ChangeNotifier {
  Store._();
  static final Store i = Store._();

  late SharedPreferences _p;
  final ValueNotifier<int> modeN = ValueNotifier(1); // 0 system, 1 light, 2 dark
  final ValueNotifier<double> scaleN = ValueNotifier(1.0);
  bool voice = true, sound = true, haptic = true, confirmUndo = true;
  bool keepAwake = true, overLimit = true, freeHit = true;
  int defPlayers = 11;
  final Map<String, String> _doneJson = {};
  int commentary = 0; // 0 every ball, 1 boundaries and wickets, 2 none
  double rate = 0.5, pitch = 1.0;
  int defOvers = 0;
  String defGround = '';
  List<Team> teams = [];
  List<MatchData> matches = [];
  List<Tournament> tournaments = [];
  List<String> grounds = [];

  bool get dark => modeN.value == 2;

  List<dynamic> _list(String key) {
    try {
      return jsonDecode(_p.getString(key) ?? '[]') as List;
    } catch (_) {
      return [];
    }
  }

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    modeN.value = _p.getInt('themeMode') ?? ((_p.getBool('dark') ?? false) ? 2 : 1);
    scaleN.value = _p.getDouble('textScale') ?? 1.0;
    keepAwake = _p.getBool('keepAwake') ?? true;
    overLimit = _p.getBool('overLimit') ?? true;
    freeHit = _p.getBool('freeHit') ?? true;
    defPlayers = _p.getInt('defPlayers') ?? 11;
    commentary = _p.getInt('commentary') ?? 0;
    pitch = _p.getDouble('pitch') ?? 1.0;
    voice = _p.getBool('voice') ?? true;
    sound = _p.getBool('sound') ?? true;
    haptic = _p.getBool('haptic') ?? true;
    confirmUndo = _p.getBool('confirmUndo') ?? true;
    rate = _p.getDouble('rate') ?? 0.5;
    defOvers = _p.getInt('defOvers') ?? 0;
    defGround = _p.getString('defGround') ?? '';
    grounds = _list('grounds').map((e) => e.toString()).toList();
    teams = _list('teams').map((e) => Team.fromJson(Map<String, dynamic>.from(e))).toList();
    try {
      matches = _list('matches').map((e) => MatchData.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      matches = [];
    }
    try {
      tournaments =
          _list('tournaments').map((e) => Tournament.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      tournaments = [];
    }
  }

  void setMode(int v) {
    modeN.value = v;
    _p.setInt('themeMode', v);
    notifyListeners();
  }

  void setDark(bool v) => setMode(v ? 2 : 1);

  void setScale(double v) {
    scaleN.value = v;
    _p.setDouble('textScale', v);
    notifyListeners();
  }

  void setCommentary(int v) {
    commentary = v;
    _p.setInt('commentary', v);
    notifyListeners();
  }

  void setPitch(double v) {
    pitch = v;
    _p.setDouble('pitch', v);
    notifyListeners();
  }

  Future<void> resetSettings() async {
    voice = true;
    sound = true;
    haptic = true;
    confirmUndo = true;
    keepAwake = true;
    overLimit = true;
    freeHit = true;
    defPlayers = 11;
    commentary = 0;
    rate = 0.5;
    pitch = 1.0;
    defOvers = 0;
    defGround = '';
    for (final k in ['voice', 'sound', 'haptic', 'confirmUndo', 'keepAwake', 'overLimit', 'freeHit', 'defPlayers', 'commentary', 'rate', 'pitch', 'defOvers', 'defGround']) {
      await _p.remove(k);
    }
    setScale(1.0);
    setMode(1);
  }

  void clearHistory() {
    matches.removeWhere((m) => m.finished);
    saveMatches();
  }

  void setVoice(bool v) {
    voice = v;
    _p.setBool('voice', v);
    notifyListeners();
  }

  void setBool(String key, bool v) {
    switch (key) {
      case 'sound':
        sound = v;
        break;
      case 'haptic':
        haptic = v;
        break;
      case 'confirmUndo':
        confirmUndo = v;
        break;
      case 'keepAwake':
        keepAwake = v;
        break;
      case 'overLimit':
        overLimit = v;
        break;
      case 'freeHit':
        freeHit = v;
        break;
    }
    _p.setBool(key, v);
    notifyListeners();
  }

  void setRate(double v) {
    rate = v;
    _p.setDouble('rate', v);
    notifyListeners();
  }

  void setDefaults(int overs, String ground, int players) {
    defOvers = overs;
    defGround = ground;
    defPlayers = players;
    _p.setInt('defOvers', overs);
    _p.setString('defGround', ground);
    _p.setInt('defPlayers', players);
    notifyListeners();
  }

  /// Renames a saved player (used when a name is edited during scoring).
  void renamePlayer(String team, String oldName, String newName) {
    final n = newName.trim();
    if (n.isEmpty) return;
    rememberTeam(team);
    final t = teams.firstWhere((t) => t.name.toLowerCase() == team.trim().toLowerCase());
    final i = t.players.indexWhere((p) => p.toLowerCase() == oldName.toLowerCase());
    final exists = t.players.any((p) => p.toLowerCase() == n.toLowerCase());
    if (i >= 0 && !exists) {
      t.players[i] = n;
      if (t.captain.toLowerCase() == oldName.toLowerCase()) t.captain = n;
    } else if (i >= 0 && exists) {
      t.players.removeAt(i);
    } else if (!exists) {
      t.players.add(n);
    }
    saveTeams();
  }

  /// Saves a ground (stadium) name so it appears in the dropdown.
  void rememberGround(String name) {
    final n = name.trim();
    if (n.isEmpty || grounds.any((g) => g.toLowerCase() == n.toLowerCase())) return;
    grounds.add(n);
    _p.setString('grounds', jsonEncode(grounds));
    notifyListeners();
  }

  /// Saves a team name (if new) so it appears in the dropdowns.
  void rememberTeam(String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    if (teams.any((t) => t.name.toLowerCase() == n.toLowerCase())) return;
    teams.add(Team(n, '', []));
    saveTeams();
  }

  /// Saves a player name under a team (creating the team if needed).
  void rememberPlayer(String team, String player) {
    final p = player.trim();
    if (p.isEmpty || team.trim().isEmpty) return;
    rememberTeam(team);
    final t = teams.firstWhere((t) => t.name.toLowerCase() == team.trim().toLowerCase());
    if (t.players.any((x) => x.toLowerCase() == p.toLowerCase())) return;
    t.players.add(p);
    saveTeams();
  }

  String exportJson() => jsonEncode({
        'teams': teams.map((e) => e.toJson()).toList(),
        'matches': matches.map((e) => e.toJson()).toList(),
        'tournaments': tournaments.map((e) => e.toJson()).toList(),
        'grounds': grounds,
      });

  bool importJson(String text) {
    try {
      final j = Map<String, dynamic>.from(jsonDecode(text));
      final t = (j['teams'] as List).map((e) => Team.fromJson(Map<String, dynamic>.from(e))).toList();
      final m =
          (j['matches'] as List).map((e) => MatchData.fromJson(Map<String, dynamic>.from(e))).toList();
      final tr = (j['tournaments'] as List)
          .map((e) => Tournament.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      teams = t;
      matches = m;
      tournaments = tr;
      _doneJson.clear();
      if (j['grounds'] is List) {
        grounds = (j['grounds'] as List).map((e) => e.toString()).toList();
        _p.setString('grounds', jsonEncode(grounds));
      }
      saveTeams();
      saveMatches();
      saveTournaments();
      return true;
    } catch (_) {
      return false;
    }
  }

  void saveTeams() {
    _p.setString('teams', jsonEncode(teams.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  void saveMatches() {
    final parts = <String>[];
    for (final m in matches) {
      if (m.finished) {
        parts.add(_doneJson.putIfAbsent(m.id, () => jsonEncode(m.toJson())));
      } else {
        _doneJson.remove(m.id);
        parts.add(jsonEncode(m.toJson()));
      }
    }
    _p.setString('matches', '[${parts.join(',')}]');
    notifyListeners();
  }

  void saveTournaments() {
    _p.setString('tournaments', jsonEncode(tournaments.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  Future<void> clearAll() async {
    teams = [];
    matches = [];
    tournaments = [];
    grounds = [];
    _doneJson.clear();
    _p.setString('grounds', '[]');
    saveTeams();
    saveMatches();
    saveTournaments();
  }

  List<String> playersOf(String team) {
    for (final t in teams) {
      if (t.name.toLowerCase() == team.toLowerCase()) return t.players;
    }
    return [];
  }

  List<PStat> stats() {
    final map = <String, PStat>{};
    PStat g(String n) => map.putIfAbsent(n.trim().toLowerCase(), () => PStat(n.trim()));
    for (final m in matches) {
      for (final i in m.innings) {
        for (final b in i.batters) {
          final s = g(b.name);
          s.matches.add(m.id);
          s.inns++;
          if (b.out) s.outs++;
          s.runs += b.runs;
          s.balls += b.balls;
          s.fours += b.fours;
          s.sixes += b.sixes;
          if (b.runs > s.hs) s.hs = b.runs;
          if (b.runs >= 100) {
            s.hundreds++;
          } else if (b.runs >= 50) {
            s.fifties++;
          }
        }
        for (final b in i.bowlers) {
          final s = g(b.name);
          s.matches.add(m.id);
          s.bBalls += b.balls;
          s.bRuns += b.runs;
          s.wkts += b.wickets;
          s.maidens += b.maidens;
          if (b.wickets > s.bestW || (b.wickets == s.bestW && b.runs < s.bestR)) {
            s.bestW = b.wickets;
            s.bestR = b.runs;
          }
        }
      }
    }
    return map.values.toList();
  }
}
