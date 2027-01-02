import 'package:flutter/material.dart';
import 'core/api.dart';
import 'screens/auth.dart';
import 'screens/admin.dart';
import 'screens/matches.dart';
import 'screens/notifications.dart';
import 'screens/profile.dart';
import 'screens/ranking.dart';
import 'screens/wallet.dart';
import 'widgets/design.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Avoid exposing exception details, request data, or session state on release screens.
  ErrorWidget.builder = (_) => const Material(child: Center(child: Text('Something went wrong. Please reopen the app.')));
  runApp(MtcApp(session:Session(HttpsTransport())));
}
class MtcApp extends StatefulWidget{
  const MtcApp({super.key,required this.session});
  final Session session;
  @override
  State<MtcApp> createState()=>_MtcAppState();
}
class _MtcAppState extends State<MtcApp> with WidgetsBindingObserver {
  bool obscured=false;
  DateTime? backgroundedAt;
  // A separate Navigator is discarded whenever the authenticated user changes.
  String? get identity=>widget.session.signedIn?widget.session.uid:null;
  @override
  void initState(){super.initState();WidgetsBinding.instance.addObserver(this);widget.session.addListener(updated);}
  void updated(){if(mounted)setState((){});}
  @override
  void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.resumed){
      final since=backgroundedAt;
      backgroundedAt=null;
      setState(()=>obscured=false);
      if(since!=null&&DateTime.now().difference(since)>const Duration(minutes:10)&&widget.session.signedIn){
        widget.session.logout().catchError((Object _){});
      }
    }else if(state==AppLifecycleState.inactive||state==AppLifecycleState.hidden||state==AppLifecycleState.paused){
      backgroundedAt??=DateTime.now();
      if(mounted)setState(()=>obscured=true);
    }
  }
  @override
  void dispose(){WidgetsBinding.instance.removeObserver(this);widget.session.removeListener(updated);widget.session.dispose();super.dispose();}
  @override
  Widget build(BuildContext context){
    final session=widget.session;
    return MaterialApp(key:ValueKey('${identity??'signed-out'}:${session.termsRequired}:${session.registrationVerificationPending}'),debugShowCheckedModeBanner:false,
      title:'Madrid Tennis Community',theme:mtcTheme(),
      builder:(ctx,child)=>Stack(fit:StackFit.expand,children:[
        if(child!=null)child,
        if(session.transport is HttpsTransport && (session.transport as HttpsTransport).isLocalTest)
          const Positioned(top:0,right:0,child:IgnorePointer(child:SafeArea(child:Material(color:Colors.deepOrange,child:Padding(padding:EdgeInsets.symmetric(horizontal:8,vertical:3),child:Text('TEST',style:TextStyle(color:Colors.white,fontSize:10,fontWeight:FontWeight.bold))))))),
        if(obscured)const ColoredBox(color:courtGreen,child:Center(child:Icon(Icons.sports_tennis,color:ballLime,size:52))),
      ]),
      home:!session.signedIn?LoginScreen(session:session):session.termsRequired?TermsGate(session:session):session.registrationVerificationPending?RegistrationVerificationScreen(session:session):HomeShell(session:session));
  }
}
class HomeShell extends StatefulWidget{
  const HomeShell({super.key,required this.session});
  final Session session;
  @override
  State<HomeShell> createState()=>_HomeShellState();
}
class _HomeShellState extends State<HomeShell>{
  int selected=0;
  bool notifying=false;
  bool get staff=>canManageMatches(widget.session);
  Widget screen()=>switch(selected){
    0=>MatchesScreen(session:widget.session),
    1=>RankingScreen(session:widget.session),
    2=>WalletScreen(session:widget.session),
    4=>staff?AdminScreen(session:widget.session):ProfileScreen(session:widget.session),
    _=>ProfileScreen(session:widget.session),
  };
  @override
  Widget build(BuildContext context){
    if(!staff && selected==4) selected=3;
    final titles=['Matches','Ranking','Wallet','Profile','Admin'];
    return Scaffold(appBar:AppBar(title:Row(children:[
      const CircleAvatar(radius:17,backgroundColor:courtGreen,child:Icon(Icons.sports_tennis,color:ballLime,size:21)),
      const SizedBox(width:10),Expanded(child:Text(titles[selected],style:const TextStyle(fontWeight:FontWeight.w900,color:courtGreen))),
    ]),actions:[IconButton(tooltip:'Notifications',onPressed:notifying?null:()async{
      setState(()=>notifying=true);
      await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>NotificationsScreen(session:widget.session)));
      if(mounted)setState(()=>notifying=false);
    },icon:const Icon(Icons.notifications_none_rounded))]),
    body:SafeArea(top:false,child:Column(children:[
      if(!widget.session.verified&&selected!=3)Material(color:const Color(0xFFFFE9CF),child:ListTile(
        dense:true,leading:const Icon(Icons.mark_email_unread_outlined,color:clay),title:const Text('Verify your account to join matches.'),
        trailing:TextButton(onPressed:()=>setState(()=>selected=3),child:const Text('Verify')))),
      Expanded(child:AnimatedSwitcher(duration:motion(context,220),
        transitionBuilder:(child,animation)=>FadeTransition(opacity:animation,child:child),
        child:KeyedSubtree(key:ValueKey(selected),child:screen()))),
    ])),
    bottomNavigationBar:NavigationBar(selectedIndex:selected,onDestinationSelected:(i)=>setState(()=>selected=i),destinations:[ 
      const NavigationDestination(icon:Icon(Icons.sports_tennis),label:'Matches'),
      const NavigationDestination(icon:Icon(Icons.leaderboard_outlined),selectedIcon:Icon(Icons.leaderboard),label:'Ranking'),
      const NavigationDestination(icon:Icon(Icons.account_balance_wallet_outlined),selectedIcon:Icon(Icons.account_balance_wallet),label:'Wallet'),
      const NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Profile'),
      if(staff) const NavigationDestination(icon:Icon(Icons.admin_panel_settings_outlined),selectedIcon:Icon(Icons.admin_panel_settings),label:'Admin'),
    ]));
  }
}
