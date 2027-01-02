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
class RegistrationTransport implements Transport {
  Json? payload;
  bool verified=false;
  int submissions=0;
  @override
  Future<ApiReply> send(String method,String path,{Json? body,String? bearer,String? refresh})async{
    if(path=='/user/register'){
      submissions++;
      payload=body;
      return ApiReply(201,{'accessToken':'one.two.three'},refreshToken:List.filled(128,'a').join());
    }
    if(path=='/user/auth')return ApiReply(200,{
      'user':{'_id':'507f1f77bcf86cd799439011','name':'Test','email':'player@example.invalid','isActive':true,'isVerified':verified},
      'termsUpdateRequired':false,'currentTermsVersion':'v1'});
    if(path=='/user/verification'){
      verified=body?['code']=='123456';
      return ApiReply(verified?200:400,{'ok':verified});
    }
    return const ApiReply(200,{'ok':true});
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
  testWidgets('native registration validates steps, sends the registration contract and opens verification',(tester)async{
    tester.view.physicalSize=const Size(900,1600);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final transport=RegistrationTransport();
    await tester.pumpWidget(MtcApp(session:Session(transport)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Account details'),findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address.'),findsOneWidget);
    expect(transport.submissions,0);
    await tester.enterText(find.byType(TextFormField).at(0),'player@example.invalid');
    await tester.enterText(find.byType(TextFormField).at(1),'Practice123');
    await tester.enterText(find.byType(TextFormField).at(2),'Practice123');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Personal information'),findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0),'Test');
    await tester.enterText(find.byType(TextFormField).at(1),'Player');
    await tester.enterText(find.byType(TextFormField).at(2),'Spain');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spain').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(3),'+34 600000000');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Tennis & community'),findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<double>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3.5 — Intermediate').last);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton,'Create account')).onPressed,isNull);
    await tester.tap(find.text('Read terms & community guidelines'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I have read the terms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton,'Create account'));
    await tester.pumpAndSettle();
    expect(transport.submissions,1);
    expect(transport.payload,{
      'email':'player@example.invalid','password':'Practice123','name':'Test','lastname':'Player',
      'phone':'+34 600000000','country':'Spain','gender':'other','ntrplvl':3.5,
      'termsAndConditions':true,'termsVersion':'v1',
    });
    expect(find.text('Welcome to MTC'),findsOneWidget);
    expect(find.text('Verify email'),findsWidgets);
    expect(tester.takeException(),isNull);
  });
}
