import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mtc_mobile/core/api.dart';
import 'package:mtc_mobile/core/data.dart';
import 'package:mtc_mobile/main.dart';

class NoNetwork implements Transport {
  @override
  Future<ApiReply> send(String method,String path,{Json? body,String? bearer,String? refresh})async{
    throw StateError('Unexpected network request');
  }
  @override void close(){}
}
void main(){
  testWidgets('signed out shell renders login without contacting production',(tester)async{
    await tester.pumpWidget(MtcApp(session:Session(NoNetwork())));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'),findsOneWidget);
    expect(find.text('Sign in'),findsOneWidget);
    expect(find.byType(TextFormField),findsNWidgets(2));
    expect(tester.takeException(),isNull);
  });
}
