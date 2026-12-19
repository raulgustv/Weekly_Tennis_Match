import 'package:intl/intl.dart';
import 'api.dart';

String euro(dynamic value) => '€${number(value).toStringAsFixed(2)}';
String dayLabel(dynamic value) {
  final date = DateTime.tryParse(str(value));
  return date == null ? 'Date to be confirmed' : DateFormat('EEE, d MMM yyyy').format(date);
}
String dateTimeLabel(dynamic value) {
  final date = DateTime.tryParse(str(value));
  return date == null ? '—' : DateFormat('d MMM yyyy · HH:mm').format(date.toLocal());
}

class Game {
  final Json raw;
  Game(this.raw);
  String get key => id(raw);
  String get status => str(raw['status']);
  String get venue => str(obj(raw['location'])['name'], 'Tennis court');
  String get address => str(obj(raw['location'])['address']);
  String get day => dayLabel(raw['date']);
  String get times => '${str(raw['startTime'])} – ${str(raw['endTime'])}';
  List<Json> get players => rows(raw['players']);
  List<Json> get backups => rows(raw['backUps']);
  List<Json> get courts => rows(raw['courts']);
  List<Json> get pairs => rows(raw['generatedMatches']);
  List<Json> get methods => rows(raw['paymentMethods']);
  int get capacity => number(raw['maxPlayers']).toInt();
  int get backupCapacity => number(raw['maxBackups']).toInt();
  double? get pricePerPlayer => capacity > 0 ? (number(raw['price']) / capacity * 100).round() / 100 : null;
  bool joined(String userId) => players.any((p) => id(p['user']) == userId);
  bool waiting(String userId) => backups.any((p) => id(p['user']) == userId);
  bool canJoin(String userId) => !joined(userId) && !waiting(userId) && status == 'Open' && players.length < capacity;
  bool canBackup(String userId) => !joined(userId) && !waiting(userId) && status == 'Full' && backups.length < backupCapacity;
  bool get walletAllowed => obj(raw['createdBy'])['walletPaymentAllowed'] == true;
  bool get closed => ['Played', 'Cancelled', 'Closed'].contains(status);
  bool get manageable => !closed;
  String get booker => id(raw['createdBy']);
  String get surfaces => courts.map((c) => str(c['surface'])).where((s) => s.isNotEmpty).toSet().join(' · ');
}

bool validSet(int a, int b) {
  if (a < 0 || b < 0) return false;
  final high = a > b ? a : b, low = a > b ? b : a;
  return (high == 6 && low <= 4) || (high == 7 && (low == 5 || low == 6));
}
bool validSuperTie(int a, int b) {
  if (a < 0 || b < 0 || a > 99 || b > 99) return false;
  final high = a > b ? a : b, low = a > b ? b : a;
  return (high == 10 && low <= 8) || (high > 10 && high - low == 2);
}
Json rankingScore({required String matchId, required String mySide,
  required int a1, required int b1, required int a2, required int b2, int? tieA, int? tieB}) {
  if (!['A', 'B'].contains(mySide) || !validSet(a1,b1) || !validSet(a2,b2)) {
    throw const FormatException('Enter two valid tennis set scores.');
  }
  final tied = (a1 > b1) != (a2 > b2);
  if (tied && (tieA == null || tieB == null || !validSuperTie(tieA, tieB))) {
    throw const FormatException('A valid super tie-break is required (first to 10, win by two).');
  }
  Json set(int a,int b) => {'gamesA': mySide == 'A' ? a : b, 'gamesB': mySide == 'A' ? b : a};
  return {'matchId': matchId, 'sets': [set(a1,b1),set(a2,b2)],
    'superTieBreak': tied
      ? {'played': true, 'pointsA': mySide == 'A' ? tieA : tieB, 'pointsB': mySide == 'A' ? tieB : tieA}
      : {'played': false}};
}
