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
  bool voice = true;
  List<Team> teams = [];
  List<MatchData> matches = [];
  List<Tournament> tournaments = [];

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
