import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/api.dart';
import '../core/links.dart';
import '../core/registration_countries.dart';
import '../widgets/design.dart';

Future<void> viewTerms(BuildContext context) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const TermsDocument()));
}
class TermsDocument extends StatefulWidget {
  const TermsDocument({super.key, this.confirmReading=false});
  final bool confirmReading;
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
        builder:(ctx,snap)=>snap.hasData?Column(children:[
        Expanded(child:SingleChildScrollView(padding:const EdgeInsets.all(22),
          child:SelectableText(snap.data!,style:const TextStyle(fontSize:15,height:1.55)))),
        if(widget.confirmReading) SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(16),child:SizedBox(width:double.infinity,
          child:FilledButton(onPressed:()=>Navigator.of(context).pop(true),child:const Text('I have read the terms'))))),
        ]):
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
        await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>RegistrationScreen(session:widget.session)));
      },child:const Text('Create an account')),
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


// Native registration uses the same server contract and terms as the web app.
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key, required this.session});
  final Session session;
  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController(), confirmation = TextEditingController();
  final first = TextEditingController(), last = TextEditingController(), phone = TextEditingController();
  int step = 0;
  bool busy = false, hidden = true, readTerms = false, accepted = false;
  String country = '';
  String? gender, error;
  double? level;
  static final levels = <double,String>{
    1.0: 'New to tennis', 1.5: 'Just starting out', 2.0: 'Developing the basics',
    2.5: 'Building consistency', 3.0: 'Lower intermediate', 3.5: 'Intermediate',
    4.0: 'Upper intermediate', 4.5: 'Advanced', 5.0: 'Strong competitive player',
  };

  @override
  void dispose() {
    for (final controller in [email,password,confirmation,first,last,phone]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? checkEmail(String? value) {
    final s = value?.trim() ?? '';
    return s.length <= 254 && RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s)
        ? null : 'Enter a valid email address.';
  }

  String? checkPassword(String? value) {
    final s = value ?? '';
    if (s.length < 6 || !RegExp(r'[A-Z]').hasMatch(s) ||
        !RegExp(r'[a-z]').hasMatch(s) || !RegExp(r'[0-9]').hasMatch(s)) {
      return 'Use 6+ characters, uppercase, lowercase and a number.';
    }
    if (utf8.encode(s).length > 72) return 'Use at most 72 UTF-8 bytes.';
    if (s != s.trim()) return 'Remove leading or trailing spaces.';
    return null;
  }

  String? checkName(String? value) {
    final s = value?.trim() ?? '';
    return s.length >= 2 && s.length <= 50 && RegExp(r"^[a-zA-ZÀ-ÿ\s'-]+$").hasMatch(s)
        ? null : 'Enter a name between 2 and 50 characters.';
  }

  Future<void> read() async {
    final result = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => const TermsDocument(confirmReading:true)));
    if (mounted && result == true) setState(() => readTerms = true);
  }

  Future<void> next() async {
    if (busy || widget.session.authBusy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (step < 2) {
      setState(() { step++; error = null; });
      return;
    }
    if (!readTerms || !accepted || level == null || gender == null) {
      setState(() => error = 'Complete your tennis level and accept the terms.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      await widget.session.authenticate('/user/register', {
        'email': email.text.trim().toLowerCase(),
        'password': password.text,
        'name': first.text.trim(),
        'lastname': last.text.trim(),
        'phone': phone.text.trim(),
        'country': country,
        'gender': gender!,
        'ntrplvl': level!,
        'termsAndConditions': true,
        'termsVersion': 'v1',
      });
      // MtcApp replaces the signed-out navigator on successful authentication.
    } catch (e) {
      if (mounted) setState(() => error = safeError(e));
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  void previous() {
    if (busy) return;
    FocusScope.of(context).unfocus();
    if (step == 0) {
      Navigator.of(context).pop();
    } else {
      setState(() { step--; error = null; });
    }
  }

  Widget field(TextEditingController controller, String label, {
    String? Function(String?)? validator, TextInputType? keyboard, List<String>? hints,
    int? maxLength, bool secret = false, String? helper,
  }) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextFormField(
    controller: controller, validator: validator, keyboardType: keyboard,
    autofillHints: hints, maxLength: maxLength, obscureText: secret && hidden,
    autocorrect: false, enableSuggestions: !secret, enabled: !busy,
    decoration: InputDecoration(labelText:label, counterText:'', helperText:helper,
      helperMaxLines: 2, errorMaxLines: 3,
      suffixIcon: secret && label == 'Password' ? IconButton(
        tooltip: hidden ? 'Show passwords' : 'Hide passwords',
        onPressed: busy ? null : () => setState(() => hidden = !hidden),
        icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined)) : null),
  ));

  List<Widget> accountFields() => [
    field(email,'Email',validator:checkEmail,keyboard:TextInputType.emailAddress,
      hints:const [AutofillHints.newUsername],maxLength:254),
    field(password,'Password',validator:checkPassword,secret:true,
      hints:const [AutofillHints.newPassword],maxLength:72,
      helper:'Use uppercase, lowercase and a number. A longer password is safer.'),
    field(confirmation,'Confirm password',secret:true,maxLength:72,
      validator:(s)=>s == password.text && (s?.isNotEmpty ?? false) ? null : 'Passwords do not match.'),
  ];

  List<Widget> personalFields() => [
    field(first,'First name',validator:checkName,hints:const [AutofillHints.givenName],maxLength:50),
    field(last,'Last name',validator:checkName,hints:const [AutofillHints.familyName],maxLength:50),
    Padding(padding:const EdgeInsets.only(bottom:12), child:Autocomplete<String>(
      initialValue:TextEditingValue(text:country),
      optionsMaxHeight:220,
      optionsBuilder:(v) {
        final query=v.text.trim().toLowerCase();
        if(query.isEmpty) return registrationCountries;
        return registrationCountries.where((c)=>c.toLowerCase().contains(query));
      },
      onSelected:(v)=>country=v,
      fieldViewBuilder:(context,controller,focusNode,onSubmitted)=>TextFormField(
        controller:controller,focusNode:focusNode,enabled:!busy,
        decoration:const InputDecoration(labelText:'Country',hintText:'Search country',prefixIcon:Icon(Icons.public)),
        onChanged:(v)=>country=v.trim(),
        validator:(v)=>registrationCountries.contains(v?.trim()) ? null : 'Select a country from the list.',
        onFieldSubmitted:(_)=>onSubmitted(),
      ),
    )),
    Padding(padding:const EdgeInsets.only(bottom:12), child:DropdownButtonFormField<String>(
      value:gender, isExpanded:true, decoration:const InputDecoration(labelText:'Gender'),
      items:const [
        DropdownMenuItem(value:'male',child:Text('Male')),
        DropdownMenuItem(value:'female',child:Text('Female')),
        DropdownMenuItem(value:'other',child:Text('Other')),
      ],
      validator:(v)=>v==null?'Select an option.':null,
      onChanged:busy?null:(v)=>setState(()=>gender=v),
    )),
    field(phone,'Phone number',maxLength:20,keyboard:TextInputType.phone,
      hints:const [AutofillHints.telephoneNumber],
      helper:'Include your international prefix, e.g. +34.',
      validator:(v)=>RegExp(r'^\+[0-9 ()-]{5,19}$').hasMatch(v?.trim()??'') &&
        (v?.replaceAll(RegExp(r'\D'),'').length ?? 0)>=6 ? null:'Enter a valid phone with country prefix.'),
  ];

  List<Widget> tennisFields() => [
    DropdownButtonFormField<double>(
      value:level, isExpanded:true,
      decoration:const InputDecoration(labelText:'Your NTRP level'),
      items:levels.entries.map((entry)=>DropdownMenuItem(value:entry.key,
        child:Text(entry.key.toStringAsFixed(1)+' — '+entry.value,overflow:TextOverflow.ellipsis))).toList(),
      validator:(v)=>v==null?'Select your current tennis level.':null,
      onChanged:busy?null:(v)=>setState(()=>level=v)),
    const SizedBox(height:12),
    const Text('Choose the level that best reflects your current ability. It helps us arrange balanced matches.'),
    const SizedBox(height:20),
    OutlinedButton.icon(onPressed:busy?null:read,icon:const Icon(Icons.article_outlined),
      label:Text(readTerms?'Read terms again':'Read terms & community guidelines')),
    CheckboxListTile(
      value:accepted,onChanged:busy||!readTerms?null:(v)=>setState(()=>accepted=v==true),
      contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,
      title:const Text('I have read and accept the terms and guidelines (v1).')),
  ];

  @override
  Widget build(BuildContext context) => PopScope(
    canPop:!busy,
    child:Scaffold(
      appBar:AppBar(title:const Text('Create account'),automaticallyImplyLeading:false,
        leading:IconButton(tooltip:'Back',onPressed:busy?null:previous,icon:const Icon(Icons.arrow_back))),
      body:SafeArea(child:Center(child:SingleChildScrollView(
        padding:const EdgeInsets.all(22),
        child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),
          child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            LinearProgressIndicator(value:(step+1)/3,minHeight:5,borderRadius:BorderRadius.circular(10)),
            const SizedBox(height:20),
            Text('Step '+(step+1).toString()+' of 3',style:const TextStyle(color:rallyGreen,fontWeight:FontWeight.w700)),
            const SizedBox(height:8),
            SectionTitle(
              ['Account details','Personal information','Tennis & community'][step],
              subtitle:['Create your sign-in details.','Tell us a little about yourself.','Find the right level and review the community rules.'][step]),
            const SizedBox(height:20),
            Form(key:form,child:AutofillGroup(onDisposeAction:AutofillContextAction.cancel,child:Column(
              key:ValueKey(step),crossAxisAlignment:CrossAxisAlignment.stretch,
              children:step==0?accountFields():step==1?personalFields():tennisFields()))),
            if(error!=null) Padding(padding:const EdgeInsets.symmetric(vertical:10),
              child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
            const SizedBox(height:12),
            FilledButton(onPressed:busy||(step==2&&!accepted)?null:next,
              child:busy?const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2)):
                Text(step==2?'Create account':'Continue')),
            if(step>0) TextButton(onPressed:busy?null:previous,child:const Text('Back')),
          ]),
        ),
      ))),
    ),
  );
}

class RegistrationVerificationScreen extends StatefulWidget {
  const RegistrationVerificationScreen({super.key,required this.session});
  final Session session;
  @override
  State<RegistrationVerificationScreen> createState()=>_RegistrationVerificationScreenState();
}

class _RegistrationVerificationScreenState extends State<RegistrationVerificationScreen>{
  final code=TextEditingController();
  bool busy=false;
  String? message;
  bool get localTest => widget.session.transport is HttpsTransport &&
      (widget.session.transport as HttpsTransport).isLocalTest;

  @override
  void dispose(){code.dispose();super.dispose();}

  Future<void> run(bool resend) async {
    if(busy||(!resend&&!RegExp(r'^\d{6}$').hasMatch(code.text))) return;
    FocusScope.of(context).unfocus();
    setState((){busy=true;message=null;});
    try{
      if(resend){
        await widget.session.request('POST','/user/resend-verification');
        if(mounted)setState(()=>message=localTest?'Check the local backend terminal for the new code.':'Check your email for the new code.');
      }else{
        await widget.session.request('POST','/user/verification',body:{'code':code.text});
        await widget.session.reloadUser();
      }
    }catch(e){
      if(mounted)setState(()=>message=safeError(e));
    }finally{
      if(mounted)setState(()=>busy=false);
    }
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Verify email')),
    body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),
      child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),
        child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          const CourtArt(height:136,child:Align(alignment:Alignment.centerLeft,
            child:Icon(Icons.mark_email_unread_outlined,color:ballLime,size:48))),
          const SizedBox(height:24),
          const SectionTitle('Welcome to MTC',subtitle:'Your account has been created. Verify your email before joining matches.'),
          const SizedBox(height:12),
          Text(localTest?'TEST mode: the six-digit code is in your local backend terminal. No email was sent.':
            'Enter the six-digit code sent to your email. It expires after 15 minutes.'),
          const SizedBox(height:18),
          TextField(controller:code,enabled:!busy,keyboardType:TextInputType.number,
            autofillHints:const [AutofillHints.oneTimeCode],maxLength:6,
            inputFormatters:[FilteringTextInputFormatter.digitsOnly],
            decoration:const InputDecoration(labelText:'Verification code'),
            onChanged:(_)=>setState((){})),
          if(message!=null) Padding(padding:const EdgeInsets.only(bottom:12),child:Text(message!)),
          FilledButton(onPressed:busy||!RegExp(r'^\d{6}$').hasMatch(code.text)?null:()=>run(false),
            child:busy?const SizedBox(width:22,height:22,child:CircularProgressIndicator(strokeWidth:2)):
              const Text('Verify email')),
          TextButton(onPressed:busy?null:()=>run(true),child:const Text('Send a new code')),
          TextButton(onPressed:busy?null:widget.session.dismissRegistrationVerification,child:const Text('Continue later')),
        ]),
      ),
    ))),
  );
}
