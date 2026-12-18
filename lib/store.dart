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
  final ValueNotifier<bool> darkN = ValueNotifier(false);
  bool voice = true, sound = true, haptic = true, confirmUndo = true;
  double rate = 0.5;
  int defOvers = 0;
  String defGround = '';
  List<Team> teams = [];
  List<MatchData> matches = [];
  List<Tournament> tournaments = [];
  List<String> grounds = [];

  bool get dark => darkN.value;

  List<dynamic> _list(String key) {
    try {
      return jsonDecode(_p.getString(key) ?? '[]') as List;
    } catch (_) {
      return [];
    }
  }

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    darkN.value = _p.getBool('dark') ?? false;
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

  void setDark(bool v) {
    darkN.value = v;
    _p.setBool('dark', v);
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
    }
    _p.setBool(key, v);
    notifyListeners();
  }

  void setRate(double v) {
    rate = v;
    _p.setDouble('rate', v);
    notifyListeners();
  }

  void setDefaults(int overs, String ground) {
    defOvers = overs;
    defGround = ground;
    _p.setInt('defOvers', overs);
    _p.setString('defGround', ground);
    notifyListeners();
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
    _p.setString('matches', jsonEncode(matches.map((e) => e.toJson()).toList()));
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
