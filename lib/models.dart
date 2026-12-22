import 'dart:convert';

String fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

String oversText(int balls) => '${balls ~/ 6}.${balls % 6}';

class Team {
  String name, captain;
  List<String> players;
  Team(this.name, this.captain, this.players);
  Map<String, dynamic> toJson() => {'name': name, 'captain': captain, 'players': players};
  factory Team.fromJson(Map<String, dynamic> j) =>
      Team(j['name'], j['captain'] ?? '', List<String>.from(j['players'] ?? []));
}

class Batter {
  String name, howOut;
  int runs, balls, fours, sixes;
  bool out, retired;
  Batter(this.name,
      {this.runs = 0, this.balls = 0, this.fours = 0, this.sixes = 0, this.out = false, this.howOut = '', this.retired = false});
  double get sr => balls == 0 ? 0 : runs * 100 / balls;
  Map<String, dynamic> toJson() =>
      {'n': name, 'r': runs, 'b': balls, 'f': fours, 's': sixes, 'o': out, 'h': howOut, 'rt': retired};
  factory Batter.fromJson(Map<String, dynamic> j) => Batter(j['n'],
      runs: j['r'], balls: j['b'], fours: j['f'], sixes: j['s'], out: j['o'], howOut: j['h'], retired: j['rt'] ?? false);
}

class Bowler {
  String name;
  int balls, runs, wickets, maidens;
  Bowler(this.name, {this.balls = 0, this.runs = 0, this.wickets = 0, this.maidens = 0});
  String get overs => oversText(balls);
  double get econ => balls == 0 ? 0 : runs * 6 / balls;
  Map<String, dynamic> toJson() =>
      {'n': name, 'b': balls, 'r': runs, 'w': wickets, 'm': maidens};
  factory Bowler.fromJson(Map<String, dynamic> j) =>
      Bowler(j['n'], balls: j['b'], runs: j['r'], wickets: j['w'], maidens: j['m']);
}

class Innings {
  String batting, bowling;
  int runs = 0, wickets = 0, balls = 0, extras = 0;
  int wides = 0, noBalls = 0, byes = 0, legByes = 0, penalty = 0;
  int target = 0;
  List<Batter> batters = [];
  List<Bowler> bowlers = [];
  int striker = -1, nonStriker = -1, curBowler = -1, lastBowler = -1;
  List<String> thisOver = [];
  int overRuns = 0, overConceded = 0;
  bool needsBowler = false, needsBatsman = false, done = false;
  List<String> fow = [];
  List<String> undo = [];
  int maxOvers, limit, maxWickets;
  bool freeHit = false;
  int partRuns = 0, partBalls = 0;
  bool overLogged = false;
  List<String> partnerships = [];
  List<String> overLog = [];
  int pA = -1, pB = -1, pRa = 0, pBa = 0, pRb = 0, pBb = 0, pEx = 0;
  List<String> pBalls = [];

  Innings(this.batting, this.bowling, {this.maxOvers = 0, this.limit = 0, this.maxWickets = 10});

  String get overs => oversText(balls);
  double get crr => balls == 0 ? 0 : runs * 6 / balls;

  Map<String, dynamic> toJson({bool withUndo = true}) => {
        'bat': batting, 'bowl': bowling, 'runs': runs, 'wkts': wickets, 'balls': balls,
        'ex': extras, 'wd': wides, 'nb': noBalls, 'by': byes, 'lb': legByes, 'pen': penalty,
        'target': target,
        'batters': batters.map((e) => e.toJson()).toList(),
        'bowlers': bowlers.map((e) => e.toJson()).toList(),
        'st': striker, 'ns': nonStriker, 'cb': curBowler, 'lbw': lastBowler,
        'over': thisOver, 'or': overRuns, 'oc': overConceded,
        'mo': maxOvers, 'lim': limit, 'mw': maxWickets, 'fh': freeHit, 'pr': partRuns, 'pb': partBalls, 'ol': overLogged,
        'parts': partnerships, 'olog': overLog,
        'pd': [pA, pB, pRa, pBa, pRb, pBb, pEx], 'pbl': pBalls,
        'nbw': needsBowler, 'nbt': needsBatsman, 'done': done, 'fow': fow,
        if (withUndo) 'undo': undo,
      };

  factory Innings.fromJson(Map<String, dynamic> j) {
    final i = Innings(j['bat'], j['bowl']);
    i.runs = j['runs'];
    i.wickets = j['wkts'];
    i.balls = j['balls'];
    i.extras = j['ex'];
    i.wides = j['wd'];
    i.noBalls = j['nb'];
    i.byes = j['by'];
    i.legByes = j['lb'];
    i.penalty = j['pen'];
    i.target = j['target'];
    i.batters =
        (j['batters'] as List).map((e) => Batter.fromJson(Map<String, dynamic>.from(e))).toList();
    i.bowlers =
        (j['bowlers'] as List).map((e) => Bowler.fromJson(Map<String, dynamic>.from(e))).toList();
    i.striker = j['st'];
    i.nonStriker = j['ns'];
    i.curBowler = j['cb'];
    i.lastBowler = j['lbw'];
    i.thisOver = List<String>.from(j['over']);
    i.overRuns = j['or'];
    i.overConceded = j['oc'];
    i.needsBowler = j['nbw'];
    i.needsBatsman = j['nbt'];
    i.done = j['done'];
    i.fow = List<String>.from(j['fow']);
    i.undo = List<String>.from(j['undo'] ?? []);
    i.maxOvers = j['mo'] ?? 0;
    i.limit = j['lim'] ?? 0;
    i.maxWickets = j['mw'] ?? 10;
    i.freeHit = j['fh'] ?? false;
    i.partRuns = j['pr'] ?? 0;
    i.partBalls = j['pb'] ?? 0;
    i.overLogged = j['ol'] ?? false;
    i.partnerships = List<String>.from(j['parts'] ?? []);
    i.overLog = List<String>.from(j['olog'] ?? []);
    final pd = List<int>.from(j['pd'] ?? [-1, -1, 0, 0, 0, 0, 0]);
    i.pA = pd[0];
    i.pB = pd[1];
    i.pRa = pd[2];
    i.pBa = pd[3];
    i.pRb = pd[4];
    i.pBb = pd[5];
    i.pEx = pd[6];
    i.pBalls = List<String>.from(j['pbl'] ?? []);
    return i;
  }

  void _copyFrom(Innings o) {
    runs = o.runs; wickets = o.wickets; balls = o.balls; extras = o.extras;
    wides = o.wides; noBalls = o.noBalls; byes = o.byes; legByes = o.legByes;
    penalty = o.penalty; target = o.target;
    batters = o.batters; bowlers = o.bowlers;
    striker = o.striker; nonStriker = o.nonStriker;
    curBowler = o.curBowler; lastBowler = o.lastBowler;
    thisOver = o.thisOver; overRuns = o.overRuns; overConceded = o.overConceded;
    needsBowler = o.needsBowler; needsBatsman = o.needsBatsman; done = o.done;
    fow = o.fow;
    maxOvers = o.maxOvers; limit = o.limit; maxWickets = o.maxWickets; freeHit = o.freeHit; partRuns = o.partRuns; partBalls = o.partBalls;
    overLogged = o.overLogged; partnerships = o.partnerships; overLog = o.overLog;
    pA = o.pA; pB = o.pB; pRa = o.pRa; pBa = o.pBa; pRb = o.pRb; pBb = o.pBb; pEx = o.pEx;
    pBalls = o.pBalls;
  }

  void _push() {
    undo.add(jsonEncode(toJson(withUndo: false)));
    if (undo.length > 12) undo.removeAt(0);
  }

  bool undoLast() {
    if (undo.isEmpty) return false;
    final s = undo.removeLast();
    final keep = undo;
    _copyFrom(Innings.fromJson(Map<String, dynamic>.from(jsonDecode(s))));
    undo = keep;
    return true;
  }

  void swap() {
    final t = striker;
    striker = nonStriker;
    nonStriker = t;
  }

  void _logOver(int no) {
    overLog.add('$no|${bowlers[curBowler].name.replaceAll('|', '/')}|$overRuns|${thisOver.join(',')}');
    overLogged = true;
  }

  void endInnings() {
    if (!overLogged && thisOver.isNotEmpty && curBowler >= 0) _logOver(balls ~/ 6 + 1);
    done = true;
    needsBowler = false;
    needsBatsman = false;
  }

  void _bat(Batter b, int r) {
    b.runs += r;
    b.balls++;
    if (r == 4) b.fours++;
    if (r == 6) b.sixes++;
  }

  String _how(String t, String f, String bowler) {
    switch (t) {
      case 'Bowled':
        return 'b $bowler';
      case 'Caught':
        return (f.isEmpty || f == bowler) ? 'c & b $bowler' : 'c $f b $bowler';
      case 'LBW':
        return 'lbw b $bowler';
      case 'Run out':
        return f.isEmpty ? 'run out' : 'run out ($f)';
      case 'Stumped':
        return 'st ${f.isEmpty ? 'wk' : f} b $bowler';
      default:
        return 'hit wicket b $bowler';
    }
  }

  static String _sayRuns(int r) {
    switch (r) {
      case 0:
        return 'Dot ball';
      case 1:
        return 'One run';
      case 2:
        return 'Two runs';
      case 3:
        return 'Three runs';
      case 4:
        return 'Four! Beautiful shot!';
      case 6:
        return 'Six! What a magnificent shot!';
      default:
        return '$r runs';
    }
  }

  /// kind: run | wd | nb | bye | lb | pen | wkt.  For wkt, [delivery] is normal | wd | nb.
  /// Returns the text to announce.
  String ball({
    required String kind,
    int r = 0,
    required int maxBalls,
    String delivery = 'normal',
    String outType = '',
    bool outNonStriker = false,
    String fielder = '',
    String nbType = 'bat',
    bool freeHitOn = true,
  }) {
    _push();
    final b = bowlers[curBowler];
    final bat = batters[striker];
    final strikerIdx = striker;
    int batR = 0;
    bool faced = false;
    final isW = kind == 'wkt';
    final di = isW ? (outNonStriker ? nonStriker : striker) : -1;
    final k = isW ? delivery : kind;
    bool legal = true;
    int total = 0;
    String label = '';
    String say = '';

    switch (k) {
      case 'wd':
        total = 1 + r;
        extras += total;
        wides += total;
        b.runs += total;
        overConceded += total;
        legal = false;
        label = r == 0 ? 'Wd' : 'Wd+$r';
        say = r == 0 ? 'Wide' : 'Wide plus $r';
        break;
      case 'nb':
        total = 1 + r;
        extras += 1;
        noBalls += 1;
        b.runs += 1;
        overConceded += 1;
        legal = false;
        faced = true;
        if (nbType == 'bat') {
          _bat(bat, r);
          b.runs += r;
          overConceded += r;
          batR = r;
          label = r == 0 ? 'Nb' : 'Nb+$r';
          say = r == 0 ? 'No ball' : 'No ball plus $r';
        } else {
          bat.balls++;
          extras += r;
          if (nbType == 'bye') {
            byes += r;
          } else {
            legByes += r;
          }
          label = 'Nb+$r${nbType == 'bye' ? 'b' : 'lb'}';
          say = 'No ball plus $r ${nbType == 'bye' ? 'byes' : 'leg byes'}';
        }
        break;
      case 'bye':
        total = r;
        extras += r;
        byes += r;
        bat.balls++;
        label = 'B$r';
        say = r == 1 ? 'Bye' : '$r byes';
        faced = true;
        break;
      case 'lb':
        total = r;
        extras += r;
        legByes += r;
        bat.balls++;
        label = 'Lb$r';
        say = r == 1 ? 'Leg bye' : '$r leg byes';
        faced = true;
        break;
      case 'pen':
        total = r;
        extras += r;
        penalty += r;
        legal = false;
        label = 'P$r';
        say = 'Penalty, $r runs';
        break;
      default:
        _bat(bat, r);
        b.runs += r;
        overConceded += r;
        total = r;
        label = '$r';
        say = _sayRuns(r);
        batR = r;
        faced = true;
    }

    runs += total;
    overRuns += total;
    if (legal) freeHit = false;
    if (k == 'nb' && freeHitOn) freeHit = true;
    if (legal) {
      balls++;
      b.balls++;
    }
    partRuns += total;
    if (legal) partBalls++;
    if (!((pA == strikerIdx && pB == nonStriker) || (pA == nonStriker && pB == strikerIdx))) {
      pA = strikerIdx;
      pB = nonStriker;
      pRa = 0;
      pBa = 0;
      pRb = 0;
      pBb = 0;
      pEx = 0;
      pBalls = [];
    }
    if (strikerIdx == pA) {
      pRa += batR;
      if (faced) pBa++;
    } else {
      pRb += batR;
      if (faced) pBb++;
    }
    pEx += total - batR;
    final owner = (k == 'wd' || k == 'pen') ? 'x' : (strikerIdx == pA ? 'a' : 'b');
    if (k != 'pen' && r.isOdd) swap();

    if (isW) {
      wickets++;
      final out = batters[di];
      out.out = true;
      out.howOut = _how(outType, fielder, b.name);
      if (outType != 'Run out') b.wickets++;
      if (striker == di) {
        striker = -1;
      } else if (nonStriker == di) {
        nonStriker = -1;
      }
      fow.add('$runs-$wickets ${out.name} (${oversText(balls)} ov)');
      label = k == 'wd' ? 'Wd W' : (k == 'nb' ? 'Nb W' : (r > 0 ? '${r}W' : 'W'));
      pBalls.add('$owner$label');
      _recordPartnership();
      say = 'Wicket! ${out.name} is out';
      if (wickets >= maxWickets) {
        done = true;
      } else {
        needsBatsman = true;
      }
    }

    thisOver.add(label);
    if (!isW) pBalls.add('$owner$label');

    if (legal && balls % 6 == 0) {
      if (overConceded == 0) b.maidens++;
      _logOver(balls ~/ 6);
      swap();
      lastBowler = curBowler;
      needsBowler = true;
    }

    if (target > 0 && runs >= target) done = true;
    if (balls >= maxBalls) done = true;
    if (done) {
      if (!overLogged && thisOver.isNotEmpty) _logOver(balls ~/ 6 + 1);
      needsBowler = false;
      needsBatsman = false;
    }
    return say;
  }

  void _recordPartnership() {
    if (pA >= 0 && pB >= 0 && pA < batters.length && pB < batters.length) {
      final na = batters[pA].name.replaceAll('|', '/');
      final nb = batters[pB].name.replaceAll('|', '/');
      partnerships.add('$na|$nb|$partRuns|$partBalls|$pRa|$pBa|$pRb|$pBb|$pEx|${pBalls.join(';')}');
    }
    partRuns = 0;
    partBalls = 0;
    pA = -1;
    pB = -1;
    pBalls = [];
  }

  /// Retires the striker or non-striker. [out] true = retired out (counts as a wicket),
  /// false = retired hurt (may come back later).
  void retire({required bool nonStrikerSide, required bool out}) {
    final idx = nonStrikerSide ? nonStriker : striker;
    if (idx < 0 || idx >= batters.length) return;
    _push();
    final bt = batters[idx];
    if (out) {
      wickets++;
      bt.out = true;
      bt.howOut = 'retired out';
      fow.add('$runs-$wickets ${bt.name} (${oversText(balls)} ov)');
    } else {
      bt.retired = true;
      bt.howOut = 'retired hurt';
    }
    _recordPartnership();
    if (striker == idx) {
      striker = -1;
    } else {
      nonStriker = -1;
    }
    if (out && wickets >= maxWickets) {
      endInnings();
    } else {
      needsBatsman = true;
    }
  }

  void addBatter(String name, bool asStriker) {
    final remaining = striker == -1 ? nonStriker : striker;
    final back = batters.indexWhere((b) => b.retired && b.name.toLowerCase() == name.toLowerCase());
    int ni;
    if (back >= 0) {
      batters[back].retired = false;
      batters[back].howOut = '';
      ni = back;
    } else {
      batters.add(Batter(name));
      ni = batters.length - 1;
    }
    if (asStriker) {
      striker = ni;
      nonStriker = remaining;
    } else {
      striker = remaining;
      nonStriker = ni;
    }
    needsBatsman = false;
  }

  int _bowlerIdx(Object x) {
    if (x is int) return x;
    final n = (x as String).trim();
    final idx = bowlers.indexWhere((b) => b.name.toLowerCase() == n.toLowerCase());
    if (idx >= 0) return idx;
    bowlers.add(Bowler(n));
    return bowlers.length - 1;
  }

  void setBowler(Object x) {
    curBowler = _bowlerIdx(x);
    needsBowler = false;
    thisOver = [];
    overRuns = 0;
    overConceded = 0;
    overLogged = false;
  }

  List<Map<String, dynamic>> overDetails() {
    final out = <Map<String, dynamic>>[];
    for (final e in overLog) {
      final p = e.split('|');
      out.add({
        'n': p[0],
        'b': p.length > 1 ? p[1] : '',
        'r': p.length > 2 ? (int.tryParse(p[2]) ?? 0) : 0,
        'l': p.length > 3 && p[3].isNotEmpty ? p[3].split(',') : <String>[],
        'live': false,
      });
    }
    if (!overLogged && thisOver.isNotEmpty && curBowler >= 0) {
      out.add({
        'n': '${balls ~/ 6 + 1}',
        'b': bowlers[curBowler].name,
        'r': overRuns,
        'l': List<String>.from(thisOver),
        'live': true,
      });
    }
    return out;
  }

  RegExp _nameRe(String old) =>
      RegExp('(?<=^|[ (])' + RegExp.escape(old) + r'(?=$|[ )])');

  void _renameBatterCore(int idx, String n) {
    if (idx >= batters.length) return;
    final old = batters[idx].name;
    final san = n.replaceAll('|', '/');
    batters[idx].name = n;
    final re = _nameRe(old);
    for (final b in batters) {
      b.howOut = b.howOut.replaceAll(re, n);
    }
    fow = fow.map((e) => e.replaceFirst(' $old (', ' $n (')).toList();
    partnerships = partnerships.map((e) {
      final p = e.split('|');
      for (var k = 0; k < 2 && k < p.length; k++) {
        if (p[k] == old.replaceAll('|', '/')) p[k] = san;
      }
      return p.join('|');
    }).toList();
  }

  void _renameBowlerCore(int idx, String n) {
    if (idx >= bowlers.length) return;
    final old = bowlers[idx].name;
    final san = n.replaceAll('|', '/');
    bowlers[idx].name = n;
    final re = _nameRe(old);
    for (final b in batters) {
      b.howOut = b.howOut.replaceAll(re, n);
    }
    overLog = overLog.map((e) {
      final p = e.split('|');
      if (p.length > 1 && p[1] == old.replaceAll('|', '/')) p[1] = san;
      return p.join('|');
    }).toList();
  }

  /// Renames a batsman everywhere, including the undo history.
  void renameBatter(int idx, String name) {
    final n = name.trim();
    if (n.isEmpty || idx >= batters.length || batters[idx].name == n) return;
    final old = batters[idx].name;
    undo = undo.map((s) {
      final t = Innings.fromJson(Map<String, dynamic>.from(jsonDecode(s)));
      if (idx < t.batters.length && t.batters[idx].name == old) t._renameBatterCore(idx, n);
      return jsonEncode(t.toJson(withUndo: false));
    }).toList();
    _renameBatterCore(idx, n);
  }

  void renameBowler(int idx, String name) {
    final n = name.trim();
    if (n.isEmpty || idx >= bowlers.length || bowlers[idx].name == n) return;
    final old = bowlers[idx].name;
    undo = undo.map((s) {
      final t = Innings.fromJson(Map<String, dynamic>.from(jsonDecode(s)));
      if (idx < t.bowlers.length && t.bowlers[idx].name == old) t._renameBowlerCore(idx, n);
      return jsonEncode(t.toJson(withUndo: false));
    }).toList();
    _renameBowlerCore(idx, n);
  }

  /// Replaces the bowler in the middle of an over (the over details are kept).
  void replaceBowler(Object x) {
    curBowler = _bowlerIdx(x);
  }
}

class MatchData {
  String id, teamA, teamB, ground, date, tossWinner, elected;
  int overs;
  List<Innings> innings = [];
  int cur = 0;
  bool finished = false;
  String result = '', winner = '', tag = '';
  String? tournamentId;

  MatchData({
    required this.id,
    required this.teamA,
    required this.teamB,
    required this.ground,
    required this.date,
    required this.overs,
    required this.tossWinner,
    required this.elected,
    this.tournamentId,
  });

  String get batFirst => elected == 'Bat' ? tossWinner : (tossWinner == teamA ? teamB : teamA);
  String get bowlFirst => batFirst == teamA ? teamB : teamA;
  Innings get inn => innings[cur];

  void startSecond({required int target, required int overs, required int limit}) {
    final f = innings[0];
    innings.add(Innings(f.bowling, f.batting, maxOvers: overs, limit: limit, maxWickets: f.maxWickets)
      ..target = target);
    cur = 1;
  }

  void finish() {
    final a = innings[0];
    if (innings.length < 2) {
      finished = true;
      result = 'Match ended';
      return;
    }
    final b = innings[1];
    final t = b.target > 0 ? b.target : a.runs + 1;
    if (b.runs >= t) {
      winner = b.batting;
      result = '$winner won by ${b.maxWickets - b.wickets} wickets';
    } else if (b.runs == t - 1) {
      winner = '';
      result = 'Match tied';
    } else {
      winner = a.batting;
      result = '$winner won by ${t - 1 - b.runs} runs';
    }
    finished = true;
    for (final i in innings) {
      i.undo = [];
    }
  }

  void abandon() {
    for (final i in innings) {
      if (!i.done) i.endInnings();
      i.undo = [];
    }
    winner = '';
    result = 'Match abandoned';
    finished = true;
  }

  Map<String, dynamic> toJson() => {
        'id': id, 'a': teamA, 'b': teamB, 'g': ground, 'd': date, 'o': overs,
        'tw': tossWinner, 'el': elected, 'cur': cur, 'fin': finished,
        'res': result, 'win': winner, 'tid': tournamentId, 'tag': tag,
        'inn': innings.map((e) => e.toJson()).toList(),
      };

  factory MatchData.fromJson(Map<String, dynamic> j) {
    final m = MatchData(
      id: j['id'], teamA: j['a'], teamB: j['b'], ground: j['g'], date: j['d'],
      overs: j['o'], tossWinner: j['tw'], elected: j['el'], tournamentId: j['tid'],
    );
    m.cur = j['cur'];
    m.finished = j['fin'];
    m.result = j['res'];
    m.winner = j['win'];
    m.tag = j['tag'] ?? '';
    m.innings =
        (j['inn'] as List).map((e) => Innings.fromJson(Map<String, dynamic>.from(e))).toList();
    for (final i in m.innings) {
      if (i.maxOvers == 0) i.maxOvers = m.overs;
    }
    return m;
  }
}

class Fixture {
  String a, b, stage;
  String? matchId;
  Fixture(this.a, this.b, [this.matchId, this.stage = 'League']);
  Map<String, dynamic> toJson() => {'a': a, 'b': b, 'm': matchId, 'st': stage};
  factory Fixture.fromJson(Map<String, dynamic> j) =>
      Fixture(j['a'], j['b'], j['m'], j['st'] ?? 'League');
}

class Tournament {
  String id, name;
  int overs;
  List<String> teams;
  List<Fixture> fixtures;
  Tournament(this.id, this.name, this.overs, this.teams, this.fixtures);
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'overs': overs, 'teams': teams,
        'fx': fixtures.map((e) => e.toJson()).toList(),
      };
  factory Tournament.fromJson(Map<String, dynamic> j) => Tournament(
        j['id'], j['name'], j['overs'], List<String>.from(j['teams']),
        (j['fx'] as List).map((e) => Fixture.fromJson(Map<String, dynamic>.from(e))).toList(),
      );
}
