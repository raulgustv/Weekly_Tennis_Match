import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mtc_mobile/core/api.dart';
import 'package:mtc_mobile/core/data.dart';

final cookie=List.filled(128,'a').join();
final rotated=List.filled(128,'b').join();
const uid='507f1f77bcf86cd799439011';
class FakeTransport implements Transport{
  final calls=<({String method,String path,String? bearer,String? refresh})>[];
  int refreshCount=0;
  bool unauthorized=false;
  bool failRefresh=false;
  bool requiresTerms=false;
  String currentTermsVersion='v1';
  bool secureCookie=true;
  Completer<void>? refreshBarrier;
  @override
  Future<ApiReply> send(String method,String path,{Json? body,String? bearer,String? refresh})async{
    calls.add((method:method,path:path,bearer:bearer,refresh:refresh));
    if(path=='/user/login')return ApiReply(200,{'accessToken':'one.two.three'},refreshToken:secureCookie?cookie:null);
    if(path=='/user/auth')return ApiReply(200,{
      'user':{'_id':uid,'name':'Test','isActive':true,'isVerified':true,'password':'not-retained','sessions':<Object?>[]},
      'termsUpdateRequired':requiresTerms,'currentTermsVersion':currentTermsVersion});
    if(path=='/user/refresh'){
      refreshCount++;
      await refreshBarrier?.future;
      return failRefresh?const ApiReply(401,{}):ApiReply(200,{'accessToken':'four.five.six'},refreshToken:rotated);
    }
    if(path=='/user/logout')return const ApiReply(200,{'ok':true});
    if(unauthorized&&bearer=='one.two.three')return const ApiReply(401,{});
    return const ApiReply(200,{'ok':true});
  }
  @override void close(){}
}
void main(){
  Future<Session> login(FakeTransport t)async{
    final s=Session(t);
    await s.authenticate('/user/login',{'email':'test@example.invalid','password':'test password'});
    addTearDown(s.dispose);
    return s;
  }
  test('private user fields are not retained; refresh cookie stays off business requests',()async{
    final t=FakeTransport();
    final s=await login(t);
    expect(s.user!.containsKey('password'),isFalse);
    expect(s.user!.containsKey('sessions'),isFalse);
    await s.request('GET','/wallet/user/funds');
    expect(t.calls.last.refresh,isNull);
    await s.logout();
    expect(s.signedIn,isFalse);
    expect(t.calls.last.refresh,cookie);
  });
  test('concurrent 401 reads refresh once and retry only once',()async{
    final t=FakeTransport();
    final s=await login(t);
    t.unauthorized=true;
    t.refreshBarrier=Completer<void>();
    final reads=Future.wait([s.request('GET','/match/view-open-match'),s.request('GET','/wallet/user/funds')]);
    await Future<void>.delayed(Duration.zero);
    t.refreshBarrier!.complete();
    await reads;
    expect(t.refreshCount,1);
    expect(t.calls.where((c)=>c.method=='GET'&&c.bearer=='four.five.six').length,2);
  });
  test('401 mutation is never automatically repeated',()async{
    final t=FakeTransport();
    final s=await login(t);
    t.unauthorized=true;
    await expectLater(s.request('POST','/wallet',body:{'amount':10,'method':'bizum'}),throwsA(isA<ApiFailure>()));
    expect(t.calls.where((c)=>c.path=='/wallet').length,1);
    expect(t.refreshCount,1);
  });
  test('failed refresh clears session',()async{
    final t=FakeTransport();
    final s=await login(t);
    t.unauthorized=true;
    t.failRefresh=true;
    await expectLater(s.request('GET','/match/view-open-match'),throwsA(isA<ApiFailure>()));
    expect(s.signedIn,isFalse);
    expect(s.user,isNull);
  });
  test('missing secure refresh cookie fails login closed',()async{
    final t=FakeTransport()..secureCookie=false;
    final s=Session(t);
    addTearDown(s.dispose);
    await expectLater(s.authenticate('/user/login',{}),throwsA(isA<ApiFailure>()));
    expect(s.signedIn,isFalse);
  });

  test('terms accepted on website unlock later versions without native reacceptance',()async{
    final t=FakeTransport()..currentTermsVersion='v2';
    final s=await login(t);
    expect(s.termsRequired,isFalse);
    await expectLater(s.acceptTerms(),throwsA(isA<ApiFailure>()));
  });
  test('pending terms block business mutations before network',()async{
    final t=FakeTransport()..requiresTerms=true;
    final s=await login(t);
    await expectLater(s.request('POST','/match/join/$uid',body:{}),throwsA(isA<ApiFailure>()));
    expect(t.calls.where((c)=>c.path.startsWith('/match/join')).isEmpty,isTrue);
  });
}
