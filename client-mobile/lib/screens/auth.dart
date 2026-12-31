import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/api.dart';
import '../core/links.dart';
import '../widgets/design.dart';

Future<void> viewTerms(BuildContext context) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const TermsDocument()));
}
class TermsDocument extends StatefulWidget {
  const TermsDocument({super.key});
  @override
  State<TermsDocument> createState()=>_TermsDocumentState();
}
class _TermsDocumentState extends State<TermsDocument> {
  String language='en';
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Terms & guidelines · v1')),
    body:Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:SegmentedButton<String>(
        segments:const [ButtonSegment(value:'en',label:Text('English')),ButtonSegment(value:'es',label:Text('Español'))],
        selected:{language},onSelectionChanged:(v)=>setState(()=>language=v.first))),
      Expanded(child:FutureBuilder<String>(future:rootBundle.loadString('assets/terms_$language.txt'),
        builder:(ctx,snap)=>snap.hasData?SingleChildScrollView(padding:const EdgeInsets.all(22),
        child:SelectableText(snap.data!,style:const TextStyle(fontSize:15,height:1.55))):
        snap.hasError?const EmptyState('Terms unavailable. Do not accept until you can read them.'):
        const Center(child:CircularProgressIndicator()))),
    ]));
}
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key,required this.session});
  final Session session;
  @override
  State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final email=TextEditingController(),password=TextEditingController();
  final form=GlobalKey<FormState>();
  bool hidden=true;
  String? error;
  @override
  void dispose(){email.dispose();password.dispose();super.dispose();}
  String? emailCheck(String? s) => s!=null && s.length<=254 && RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s.trim())?null:'Enter a valid email address.';
  Future<void> signIn() async {
    if (!form.currentState!.validate() || widget.session.authBusy)return;
    FocusScope.of(context).unfocus();
    setState(()=>error=null);
    try {
      await widget.session.authenticate('/user/login',{'email':email.text.trim(),'password':password.text});
    } catch (e) {
      if(mounted)setState(()=>error=safeError(e));
    } finally {if(mounted)password.clear();}
  }
  Future<void> reset() async {
    final address=await showDialog<String>(context:context,builder:(_)=>ResetDialog(initialEmail:email.text.trim()));
    if(address==null || !mounted)return;
    if(emailCheck(address)!=null){tell(context,'Enter a valid email address.');return;}
    try {await widget.session.resetPassword(address);if(mounted)tell(context,'If the account exists, check your email for reset instructions.');}
    catch(e){if(mounted)tell(context,safeError(e));}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(
    padding:const EdgeInsets.all(22),child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),
    child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      CourtArt(height:222,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.end,children:[
        const Icon(Icons.sports_tennis,color:ballLime,size:32),const SizedBox(height:18),
        Text('Madrid Tennis\nCommunity',style:Theme.of(context).textTheme.headlineMedium?.copyWith(color:Colors.white,fontWeight:FontWeight.w900,height:1.04)),
        const SizedBox(height:10),const Text('Your next match starts here.',style:TextStyle(color:Color(0xFFC9DDCC))),
      ])),
      const SizedBox(height:28),
      const SectionTitle('Welcome back',subtitle:'Sign in to find your next match.'),
      const SizedBox(height:18),
      Form(key:form,child:AutofillGroup(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        TextFormField(controller:email,keyboardType:TextInputType.emailAddress,autofillHints:const [AutofillHints.username],
          autocorrect:false,enableSuggestions:false,maxLength:254,validator:emailCheck,
          decoration:const InputDecoration(labelText:'Email',prefixIcon:Icon(Icons.mail_outline),counterText:'')),
        const SizedBox(height:12),
        TextFormField(controller:password,obscureText:hidden,autofillHints:const [AutofillHints.password],
          autocorrect:false,enableSuggestions:false,maxLength:80,validator:(v)=>v==null||v.isEmpty?'Enter your password.':null,
          decoration:InputDecoration(labelText:'Password',counterText:'',prefixIcon:const Icon(Icons.lock_outline),
            suffixIcon:IconButton(tooltip:hidden?'Show password':'Hide password',onPressed:()=>setState(()=>hidden=!hidden),
            icon:Icon(hidden?Icons.visibility_outlined:Icons.visibility_off_outlined))),
          onFieldSubmitted:(_)=>signIn()),
        Align(alignment:Alignment.centerRight,child:TextButton(onPressed:widget.session.authBusy?null:reset,child:const Text('Forgot password?'))),
        if(error!=null) Padding(padding:const EdgeInsets.only(bottom:10),child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
        FilledButton(onPressed:widget.session.authBusy?null:signIn,child:widget.session.authBusy?
          const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2)):
          const Text('Sign in')),
      ]))),
      const SizedBox(height:12),
      OutlinedButton(onPressed:widget.session.authBusy?null:()async{
        try{await openMtcLink(MtcLink.auth);}catch(e){if(context.mounted)tell(context,safeError(e));}
      },child:const Text('Create an account on MTC')),
      TextButton(onPressed:()=>viewTerms(context),child:const Text('Terms & community guidelines')),
    ]))))));
}

class TermsGate extends StatefulWidget {
  const TermsGate({super.key,required this.session});
  final Session session;
  @override
  State<TermsGate> createState()=>_TermsGateState();
}
class _TermsGateState extends State<TermsGate> {
  bool checked=false,busy=false;
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Community terms'),actions:[
    IconButton(tooltip:'Sign out',onPressed:busy?null:()async{try{await widget.session.logout();}catch(_){}},icon:const Icon(Icons.logout))]),
    body:ListView(padding:const EdgeInsets.all(24),children:[
      const CourtArt(height:130,child:Align(alignment:Alignment.centerLeft,child:Icon(Icons.gavel_rounded,color:ballLime,size:44))),
      const SizedBox(height:24),const SectionTitle('Review the terms',subtitle:'You must accept the current community rules before using the app.'),
      const SizedBox(height:20),
      if(widget.session.termsVersion=='v1') ...[
        OutlinedButton.icon(onPressed:()=>viewTerms(context),icon:const Icon(Icons.article_outlined),label:const Text('Read English / Spanish terms')),
        CheckboxListTile(contentPadding:EdgeInsets.zero,value:checked,onChanged:busy?null:(v)=>setState(()=>checked=v==true),
          title:const Text('I have read and accept the terms and guidelines (v1).')),
        FilledButton(onPressed:checked&&!busy?()async{
          setState(()=>busy=true);try{await widget.session.acceptTerms();}catch(e){if(context.mounted)tell(context,safeError(e));}
          finally{if(mounted)setState(()=>busy=false);}
        }:null,child:const Text('Accept and continue')),
      ]else ...[
        const Text('A new version is available. To avoid accepting unseen terms, sign in to the website and review the current version there.'),
        OutlinedButton(onPressed:()async{try{await openMtcLink(MtcLink.auth);}catch(e){if(context.mounted)tell(context,safeError(e));}},child:const Text('Open website')),
        TextButton(onPressed:()async{try{await widget.session.reloadUser();}catch(e){if(context.mounted)tell(context,safeError(e));}},child:const Text('Check again')),
      ],
    ]));
}


class ResetDialog extends StatefulWidget {
  const ResetDialog({super.key,required this.initialEmail});
  final String initialEmail;
  @override
  State<ResetDialog> createState()=>_ResetDialogState();
}
class _ResetDialogState extends State<ResetDialog> {
  late final TextEditingController email;
  @override
  void initState(){super.initState();email=TextEditingController(text:widget.initialEmail);}
  @override
  void dispose(){email.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>AlertDialog(
    title:const Text('Reset password'),
    content:TextField(controller:email,keyboardType:TextInputType.emailAddress,maxLength:254,
      decoration:const InputDecoration(labelText:'Email address')),
    actions:[
      TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
      FilledButton(onPressed:()=>Navigator.pop(context,email.text.trim()),child:const Text('Send email')),
    ]);
}
