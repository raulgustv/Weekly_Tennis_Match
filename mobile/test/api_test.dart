import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mtc_mobile/api.dart';

class MemoryStore implements RefreshStore {
  String? value;
  @override Future<String?> read() async => value;
  @override Future<void> write(String v) async {value=v;}
  @override Future<void> clear() async {value=null;}
}
void main() {
  test('parallel 401 responses share refresh and store a rotated cookie', () async {
    final store=MemoryStore();
    int refreshes=0;
    final client=MockClient((req) async {
      if(req.url.path.endsWith('/login')) {
        return http.Response(jsonEncode({'accessToken':'old','user':{'_id':'a'}}),200,
          headers:{'set-cookie':'refreshToken=first; Path=/api/user; HttpOnly; Secure'});
      }
      if(req.url.path.endsWith('/refresh')) {
        refreshes++;
        expect(req.headers['cookie'],'refreshToken=first');
        await Future<void>.delayed(const Duration(milliseconds:20));
        return http.Response(jsonEncode({'accessToken':'new'}),200,
          headers:{'set-cookie':'refreshToken=rotated; Path=/api/user; HttpOnly; Secure'});
      }
      return req.headers['authorization']=='Bearer new'?http.Response('{"ok":true}',200):http.Response('{"message":"expired"}',401);
    });
    final api=Api(client:client,store:store,baseUrl:'https://test.example/api');
    await api.login('foo@example.com','test');
    final result=await Future.wait([api.get('/profile'),api.get('/match/view-all')]);
    expect(refreshes,1);
    expect(store.value,'rotated');
    expect(result.every((e)=>obj(e)['ok']==true),true);
  });
}
