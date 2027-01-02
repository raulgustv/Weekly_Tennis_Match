import 'dart:math' as math;

typedef Json = Map<String, Object?>;

Json object(Object? value) => value is Map<String, Object?>
    ? value
    : <String, Object?>{};
List<Json> objects(Object? value) => value is List<Object?>
    ? value.whereType<Map<String, Object?>>().toList(growable: false)
    : const [];
String string(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;
num? number(Object? value) => value is num && value.isFinite ? value : null;
bool flag(Object? value) => value == true;
String idOf(Object? value) => value is String ? value : string(object(value)['_id']);
bool validId(String value) => RegExp(r'^[a-fA-F0-9]{24}$').hasMatch(value);
String mongoId(String value) {
  if (!validId(value)) throw const FormatException('Invalid item identifier');
  return value;
}
String person(Object? value) {
  final p = object(value);
  final name = [string(p['name']), string(p['lastname'])].where((s) => s.isNotEmpty).join(' ');
  return name.isEmpty ? 'Player' : name;
}
String money(Object? value) => number(value) == null ? '—' : '€${number(value)!.toStringAsFixed(2)}';
String dateOnly(Object? value) {
  final raw = string(value);
  final d = DateTime.tryParse(raw);
  if (d == null) return 'Date unavailable';
  const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  // Match dates are calendar dates in Madrid, not device-local timestamps.
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}
String dateInput(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String human(String s) => s.replaceAll('_', ' ');

class MatchInfo {
  MatchInfo(this.raw);
  final Json raw;
  String get id => idOf(raw);
  String get status => string(raw['status']);
  String get venue => string(object(raw['location'])['name'], 'Tennis club');
  String get address => string(object(raw['location'])['address']);
  String get date => dateOnly(raw['date']);
  String get time => '${string(raw['startTime'])} – ${string(raw['endTime'])}';
  List<Json> get players => objects(raw['players']);
  List<Json> get backups => objects(raw['backUps']);
  List<Json> get courts => objects(raw['courts']);
  int get capacity => math.max(0, number(raw['maxPlayers'])?.toInt() ?? 0);
  int get backupCapacity => math.max(0, number(raw['maxBackups'])?.toInt() ?? 0);
  int get spots => math.max(0, capacity - players.length);
  double get occupancy => capacity == 0 ? 0 : (players.length / capacity).clamp(0, 1).toDouble();
  num? get price => capacity > 0 && number(raw['price']) != null && number(raw['price'])! >= 0
      ? (number(raw['price'])! / capacity * 100).round() / 100 : null;
  bool isPlayer(String uid) => uid.isNotEmpty && players.any((p) => idOf(p['user']) == uid);
  bool isBackup(String uid) => uid.isNotEmpty && backups.any((p) => idOf(p['user']) == uid);
  bool isMine(String uid) => isPlayer(uid) || isBackup(uid);
  bool canJoin(String uid) => validId(id) && !isMine(uid) && status == 'Open' && spots > 0;
  bool canBackup(String uid) => validId(id) && !isMine(uid) && status == 'Full' && backups.length < backupCapacity;
  bool get walletAllowed => flag(object(raw['createdBy'])['walletPaymentAllowed']);
  List<Json> get methods {
    const allowed = {'bizum','revolut','paypal','cash','wallet'};
    final seen = <String>{};
    return objects(raw['paymentMethods']).where((m) {
      final type = string(m['type']);
      return allowed.contains(type) && (type != 'wallet' || walletAllowed) && seen.add(type);
    }).toList();
  }
}

bool validSet(int a, int b) {
  final hi = math.max(a,b), lo = math.min(a,b);
  return lo >= 0 && ((hi == 6 && lo <= 4) || (hi == 7 && (lo == 5 || lo == 6)));
}
bool validTieBreak(int a, int b) {
  final hi = math.max(a,b), lo = math.min(a,b);
  return lo >= 0 && hi <= 99 && ((hi == 10 && lo <= 8) || (hi > 10 && hi - lo == 2));
}
Json rankingResult(String matchId, String mySide, List<int> scores, List<int>? tieBreak) {
  if (!validId(matchId) || !{'A','B'}.contains(mySide) || scores.length != 4 ||
      !validSet(scores[0], scores[1]) || !validSet(scores[2], scores[3])) {
    throw const FormatException('Enter two valid set scores.');
  }
  final tied = (scores[0] > scores[1]) != (scores[2] > scores[3]);
  if (tied && (tieBreak == null || tieBreak.length != 2 || !validTieBreak(tieBreak[0], tieBreak[1]))) {
    throw const FormatException('Enter a valid match tie-break (first to 10, by two).');
  }
  if (!tied && tieBreak != null) throw const FormatException('A tie-break is not needed.');
  final meA = mySide == 'A';
  Json set(int a, int b) => {'gamesA': meA ? a : b, 'gamesB': meA ? b : a};
  final tb = tied ? tieBreak! : <int>[];
  return {
    'matchId': matchId,
    'sets': [set(scores[0], scores[1]), set(scores[2], scores[3])],
    'superTieBreak': tied
        ? {'played': true, 'pointsA': tb[meA ? 0 : 1], 'pointsB': tb[meA ? 1 : 0]}
        : {'played': false},
  };
}


// UI candidates only; the server remains the authority for vote eligibility.
List<Json> voteCandidates(MatchInfo match,String uid) {
  if(match.status!='Played'||!match.isPlayer(uid)) return [];
  final roster=<String,Json>{
    for(final p in match.players)
      if(validId(idOf(p['user']))) idOf(p['user']):object(p['user']),
  };
  final eligible=<String,Json>{};
  for(final g in objects(match.raw['generatedMatches'])){
    final a=object(g['teamA']),b=object(g['teamB']);
    final members=[a['player1'],a['player2'],b['player1'],b['player2']];
    if(!members.any((v)=>idOf(v)==uid)) continue;
    for(final v in members){
      final id=idOf(v);
      if(!validId(id)||id==uid)continue;
      final data=object(v);
      eligible[id]={...(roster[id]??<String,Object?>{}),...data,'_id':id};
    }
  }
  return eligible.values.toList();
}
