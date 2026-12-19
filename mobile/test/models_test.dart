import 'package:flutter_test/flutter_test.dart';
import 'package:mtc_mobile/models.dart';

void main() {
  test('backup list is only offered for full games with capacity', () {
    final game=Game({'status':'Full','maxPlayers':4,'maxBackups':2,'price':20,
      'players':[{'user':{'_id':'joined'}}],'backUps':[{'user':{'_id':'backup'}}]});
    expect(game.canBackup('new'),true);
    expect(game.canBackup('joined'),false);
    expect(game.canBackup('backup'),false);
    expect(game.canJoin('new'),false);
    expect(game.pricePerPlayer,5);
  });
  test('score validation matches server contract', () {
    expect(validSet(6,5),false);
    expect(validSet(7,6),true);
    expect(validSuperTie(10,9),false);
    expect(validSuperTie(13,11),true);
    expect(()=>rankingScore(matchId:'x',mySide:'A',a1:6,b1:0,a2:3,b2:6),throwsFormatException);
  });
  test('player B score is translated to database A/B orientation', () {
    final result=rankingScore(matchId:'x',mySide:'B',a1:6,b1:3,a2:4,b2:6,tieA:10,tieB:8);
    expect(result['sets'],[{'gamesA':3,'gamesB':6},{'gamesA':6,'gamesB':4}]);
    expect(result['superTieBreak'],{'played':true,'pointsA':8,'pointsB':10});
  });
}
