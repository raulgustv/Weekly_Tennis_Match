import 'package:flutter_test/flutter_test.dart';
import 'package:mtc_mobile/core/data.dart';
import 'package:mtc_mobile/core/api.dart';

const id='507f1f77bcf86cd799439011';
const other='507f1f77bcf86cd799439012';
void main(){
  test('match backup opens only in Full and capacity is enforced',(){
    final base=<String,Object?>{'_id':id,'status':'Full','maxPlayers':4,'maxBackups':1,'price':20,
      'players':[{'user':other}],'backUps':[]};
    final m=MatchInfo(base);
    expect(m.canBackup(id),isTrue);
    expect(m.canJoin(id),isFalse);
    expect(MatchInfo({...base,'status':'Open'}).canBackup(id),isFalse);
    expect(MatchInfo({...base,'backUps':[{'user':other}]}).canBackup(id),isFalse);
    expect(MatchInfo({...base,'players':[{'user':{'_id':id}}]}).canBackup(id),isFalse);
    expect(m.price,5);
  });
  test('wallet method requires host permission and methods are deduplicated',(){
    final base=<String,Object?>{'paymentMethods':[{'type':'wallet'},{'type':'bizum'},{'type':'bizum'},{'type':'unsafe'}]};
    expect(MatchInfo(base).methods.map((m)=>m['type']),['bizum']);
    expect(MatchInfo({...base,'createdBy':{'walletPaymentAllowed':true}}).methods.map((m)=>m['type']),['wallet','bizum']);
  });
  test('ranking score translates player B to server A/B and requires tie-break',(){
    final data=rankingResult(id,'B',[6,3,4,6],[10,8]);
    expect(data['sets'],[{'gamesA':3,'gamesB':6},{'gamesA':6,'gamesB':4}]);
    expect(data['superTieBreak'],{'played':true,'pointsA':8,'pointsB':10});
    expect(()=>rankingResult(id,'A',[6,3,4,6],null),throwsFormatException);
    expect(()=>rankingResult(id,'A',[7,0,6,0],null),throwsFormatException);
    expect(()=>rankingResult(id,'A',[6,0,6,0],[10,0]),throwsFormatException);
  });
  test('HTTPS origin and API path validation rejects unsafe destinations',(){
    expect(HttpsTransport.validateOrigin('http://10.0.2.2:7000').host,'10.0.2.2');
    for(final origin in ['http://10.0.2.2:8000','http://localhost:7000','http://example.org','https://user@example.org','https://example.org/other','https://example.org:8080','https://example.org?x=1']){
      expect(()=>HttpsTransport.validateOrigin(origin),throwsFormatException);
    }
    final u=HttpsTransport.validateOrigin('https://example.org');
    expect(HttpsTransport.endpoint(u,'/user/auth').toString(),'https://example.org/api/user/auth');
    for(final path in ['//evil.org','/../auth','/user/%2e%2e','/user/auth?query=x','https://evil.org']){
      expect(()=>HttpsTransport.endpoint(u,path),throwsFormatException);
    }
  });
  test('vote candidates include only fellow court players and have roster fallback',(){
    const partner='507f1f77bcf86cd799439013';
    const opponent='507f1f77bcf86cd799439014';
    const unrelated='507f1f77bcf86cd799439015';
    final raw=<String,Object?>{
      '_id':id,'status':'Played',
      'players':[{'user':{'_id':id,'name':'Me'}},{'user':{'_id':partner,'name':'Partner'}},{'user':{'_id':opponent,'name':'Opponent'}}],
      'generatedMatches':[
        {'teamA':{'player1':id,'player2':partner},'teamB':{'player1':{'_id':opponent,'name':'Opponent'},'player2':null}},
        {'teamA':{'player1':unrelated,'player2':partner},'teamB':{}},
      ],
    };
    expect(voteCandidates(MatchInfo(raw),id).map(idOf).toSet(),{partner,opponent});
    expect(person(voteCandidates(MatchInfo(raw),id).first),'Partner');
    expect(voteCandidates(MatchInfo({...raw,'status':'Closed'}),id),isEmpty);
    expect(voteCandidates(MatchInfo(raw),unrelated),isEmpty);
  });
}
