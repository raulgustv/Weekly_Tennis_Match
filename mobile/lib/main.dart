import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'pages.dart';

const forest = Color(0xFF173B2D);
const lime = Color(0xFFE0F27B);
const paper = Color(0xFFF4F6F0);
const ink = Color(0xFF152A21);
const muted = Color(0xFF62736A);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MtcApp(api: Api()));
}

class MtcApp extends StatelessWidget {
  final Api api;
  const MtcApp({super.key, required this.api});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Madrid Tennis Community',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: forest, primary: forest, secondary: lime, surface: Colors.white),
      scaffoldBackgroundColor: paper, useMaterial3: true,
      appBarTheme: const AppBarTheme(backgroundColor: paper, foregroundColor: ink, elevation: 0, centerTitle: false),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFDCE3D9))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFDCE3D9))),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15)),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        minimumSize: const Size(0, 49), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
      navigationBarTheme: const NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: lime),
    ),
    home: SessionRoot(api: api),
  );
}
class SessionRoot extends StatefulWidget {
  final Api api;
  const SessionRoot({super.key, required this.api});
  @override State<SessionRoot> createState() => _SessionRootState();
}
class _SessionRootState extends State<SessionRoot> {
  Json? user;
  bool loading = true, terms = false;
  String? error;
  Api get api => widget.api;
  @override void initState() {
    super.initState();
    api.onExpired = () { if (mounted) setState(() {user=null; terms=false; loading=false; error=null;}); };
    restore();
  }
  Future<void> restore() async {
    setState(() {loading=true; error=null;});
    try {
      if (await api.restore()) await loadMe();
    } on ApiError catch (e) {
      if (mounted && e.status != 401 && e.status != 403) setState(() => error=e.message);
    } catch (e) { if (mounted) setState(() => error='Unable to restore the saved session.'); }
    finally { if (mounted) setState(() => loading=false); }
  }
  Future<void> loadMe() async {
    final auth = obj(await api.get('/user/auth'));
    final next = obj(auth['user']);
    if (id(next).isEmpty) throw const ApiError('Invalid user profile.');
    if (mounted) setState(() {user=next; terms=auth['termsUpdateRequired']==true;});
  }
  Future<void> login(String email, String password) async {
    await api.login(email,password);
    await loadMe();
  }
  Future<void> logout() async {
    try { await api.logout(); } catch (_) {}
    if (mounted) setState(() {user=null; terms=false; loading=false; error=null;});
  }
  @override void dispose() {api.onExpired=null; super.dispose();}
  @override Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (error != null) return Scaffold(body: SafeArea(child: Center(child: Padding(padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [Text(error!), FilledButton(onPressed: restore, child: const Text('Retry')), TextButton(onPressed: logout, child: const Text('Sign out'))])))));
    if (user == null) return SignIn(onLogin: login, api: api);
    if (terms) return TermsGate(api: api, onAccepted: loadMe, onLogout: logout);
    return HomeShell(api: api, user: user!, onUserChanged: loadMe, onLogout: logout);
  }
}

class SignIn extends StatefulWidget {
  final Future<void> Function(String,String) onLogin;
  final Api api;
  const SignIn({super.key,required this.onLogin,required this.api});
  @override State<SignIn> createState() => _SignInState();
}
class _SignInState extends State<SignIn> {
  final email=TextEditingController(), password=TextEditingController();
  bool busy=false, hidden=true;
  String? error;
  Future<void> submit() async {
    if (busy) return;
    if (!email.text.contains('@') || password.text.isEmpty) {setState(()=>error='Enter your email and password.');return;}
    setState((){busy=true;error=null;});
    try {await widget.onLogin(email.text,password.text);}
    catch(e){if(mounted)setState(()=>error=readable(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override void dispose(){email.dispose();password.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    backgroundColor: forest,
    body: SafeArea(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints:const BoxConstraints(maxWidth:440), child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        const Icon(Icons.sports_tennis_rounded,color:lime,size:56),
        const SizedBox(height:18),
        const Text('MADRID TENNIS\nCOMMUNITY',textAlign:TextAlign.center,style:TextStyle(fontSize:29,height:1.04,fontWeight:FontWeight.w900,letterSpacing:1.1,color:Colors.white)),
        const SizedBox(height:10),const Text('Get on court.',textAlign:TextAlign.center,style:TextStyle(color:lime,fontSize:17)),
        const SizedBox(height:36),
        Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(color:paper,borderRadius:BorderRadius.circular(24)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          const Text('Welcome back',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800,color:ink)),
          const SizedBox(height:6),const Text('Sign in with your MTC account.',style:TextStyle(color:muted)),
          const SizedBox(height:22),
          TextField(controller:email,keyboardType:TextInputType.emailAddress,autofillHints:const[AutofillHints.email],decoration:const InputDecoration(labelText:'Email',prefixIcon:Icon(Icons.mail_outline))),
          const SizedBox(height:12),
          TextField(controller:password,obscureText:hidden,autofillHints:const[AutofillHints.password],onSubmitted:(_)=>submit(),decoration:InputDecoration(labelText:'Password',prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(onPressed:()=>setState(()=>hidden=!hidden),icon:Icon(hidden?Icons.visibility_outlined:Icons.visibility_off_outlined)))),
          if(error!=null) Padding(padding:const EdgeInsets.only(top:12),child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
          const SizedBox(height:18),FilledButton(onPressed:busy?null:submit,child:Text(busy?'Signing in…':'Sign in')),
          TextButton(onPressed:busy?null:() async {
            if(!email.text.contains('@')){setState(()=>error='Enter your email first.');return;}
            await runAction(context,()=>widget.api.post('/profile/reset-password',{'email':email.text.trim()}),'If the account exists, a reset email will be sent.');
          },child:const Text('Forgot password?')),
          TextButton(onPressed:()=>openWeb(context,'/auth'),child:const Text('Create an account on the website'))
        ])),
      ]))))));
}

class TermsGate extends StatefulWidget {
  final Api api; final Future<void> Function() onAccepted,onLogout;
  const TermsGate({super.key,required this.api,required this.onAccepted,required this.onLogout});
  @override State<TermsGate> createState()=>_TermsGateState();
}
class _TermsGateState extends State<TermsGate>{
 bool read=false,agree=false,busy=false;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Terms update')),body:SafeArea(child:ListView(padding:const EdgeInsets.all(22),children:[
   const Text('Please review the updated terms',style:TextStyle(fontSize:28,fontWeight:FontWeight.bold)),
   const SizedBox(height:12),const Text('You must accept the current MTC terms before continuing.'),
   OutlinedButton(onPressed:()async{if(await openWeb(context,'/terms-and-conditions')&&mounted)setState(()=>read=true);},child:const Text('Read terms and conditions')),
   CheckboxListTile(value:agree,onChanged:read?(v)=>setState(()=>agree=v??false):null,title:const Text('I have read and accept the current terms.')),
   FilledButton(onPressed:agree&&!busy?()async{setState(()=>busy=true);try{await widget.api.post('/user/terms/accept',{'accept':true});await widget.onAccepted();}catch(e){if(mounted)notifyUser(context,readable(e));}finally{if(mounted)setState(()=>busy=false);}}:null,child:const Text('Accept and continue')),
   TextButton(onPressed:widget.onLogout,child:const Text('Sign out'))
 ])));
}

Future<bool> openWeb(BuildContext context,String path) async {
  try {
    final opened=await launchUrl(Uri.parse('https://madridtenniscommunity.es$path'),mode:LaunchMode.externalApplication);
    if(!opened&&context.mounted)notifyUser(context,'Unable to open the website.');
    return opened;
  }catch(_){if(context.mounted)notifyUser(context,'Unable to open the website.');return false;}
}
