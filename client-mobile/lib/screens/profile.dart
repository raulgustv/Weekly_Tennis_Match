import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/links.dart';
import '../widgets/design.dart';
import 'auth.dart';
import 'admin.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key,required this.session});
  final Session session;
  @override
  State<ProfileScreen> createState()=>_ProfileScreenState();
}
class _ProfileScreenState extends State<ProfileScreen>{
  bool busy=false;
  Future<void> run(Future<void> Function() task)async{
    if(busy)return;
    setState(()=>busy=true);
    try{await task();}catch(e){if(mounted)tell(context,safeError(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> edit()async{
    final result=await showDialog<Json>(context:context,builder:(_)=>EditProfile(user:widget.session.user??{}));
    if(result==null||!mounted)return;
    await run(()async{
      await widget.session.request('PUT','/profile/update',body:result);
      await widget.session.reloadUser();
      if(mounted)tell(context,'Profile updated.');
    });
  }
  Future<void> verify()async{
    final code=await showDialog<String>(context:context,builder:(_)=>const VerificationDialog());
    if(code==null||!mounted)return;
    await run(()async{
      await widget.session.request('POST','/user/verification',body:{'code':code});
      await widget.session.reloadUser();
      if(mounted)tell(context,'Your email is verified.');
    });
  }
  @override
  Widget build(BuildContext context){
    final user=widget.session.user??{};
    final name=person(user);
    return RefreshIndicator(onRefresh:()=>run(widget.session.reloadUser),child:ListView(
      physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(18),children:[
        Panel(child:Column(children:[
          CircleAvatar(radius:38,backgroundColor:ballLime,foregroundColor:courtGreen,child:Text(name.characters.first.toUpperCase(),style:const TextStyle(fontSize:29,fontWeight:FontWeight.w900))),
          const SizedBox(height:12),Text(name,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:23,color:courtGreen)),
          Text(string(user['email']),textAlign:TextAlign.center,style:const TextStyle(color:Colors.black54)),
          const SizedBox(height:10),Wrap(spacing:8,children:[
            StatusPill(widget.session.verified?'Verified':'Not verified'),
            StatusPill('NTRP ${number(user['ntrplvl'])??'—'}'),
          ]),
          if(!widget.session.verified)...[
            const SizedBox(height:12),FilledButton(onPressed:busy?null:verify,child:const Text('Verify email')),
            TextButton(onPressed:busy?null:()=>run(()async{
              await widget.session.request('POST','/user/resend-verification');
              if(context.mounted)tell(context,widget.session.transport is HttpsTransport && (widget.session.transport as HttpsTransport).isLocalTest ? 'Check the local backend terminal for the verification code.' : 'Check your email for the verification code.');
            }),child:const Text('Send a new code')),
          ]
        ])),
        const SizedBox(height:18),const SectionTitle('Account'),const SizedBox(height:10),
        Panel(padding:4,child:Column(children:[
          ListTile(leading:const Icon(Icons.edit_outlined),title:const Text('Edit profile'),trailing:const Icon(Icons.chevron_right),onTap:busy?null:edit),
          ListTile(leading:const Icon(Icons.emoji_events_outlined),title:const Text('Tennis level'),subtitle:Text('NTRP ${number(user['ntrplvl'])??'—'}')),
          ListTile(leading:const Icon(Icons.phone_outlined),title:const Text('Phone'),subtitle:Text(string(user['phone'],'Not set'))),
          ListTile(leading:const Icon(Icons.settings_outlined),title:const Text('Account settings & deletion'),trailing:const Icon(Icons.open_in_new),
            onTap:busy?null:()=>run(()=>openMtcLink(MtcLink.profile))),
          if({'admin','booker'}.contains(user['role']))
            ListTile(leading:const Icon(Icons.admin_panel_settings_outlined),title:const Text('Administration'),subtitle:const Text('Open web dashboard'),trailing:const Icon(Icons.open_in_new),
            onTap:busy?null:()=>run(()=>openMtcLink(MtcLink.admin))),
        ])),
        const SizedBox(height:18),const SectionTitle('Help & privacy'),const SizedBox(height:10),
        Panel(padding:4,child:Column(children:[
          ListTile(leading:const Icon(Icons.help_outline),title:const Text('Help centre'),trailing:const Icon(Icons.open_in_new),onTap:busy?null:()=>run(()=>openMtcLink(MtcLink.help))),
          ListTile(leading:const Icon(Icons.article_outlined),title:const Text('Terms & guidelines'),onTap:()=>viewTerms(context)),
          const ListTile(leading:Icon(Icons.security_outlined),title:Text('Session privacy'),subtitle:Text('Credentials are not saved to device storage. Sign in again after closing the app.')),
        ])),
        const SizedBox(height:18),OutlinedButton.icon(onPressed:busy?null:()async{
          if(!await confirmAction(context,'Sign out?','Your local session will be cleared and the server session will be revoked when reachable.',action:'Sign out'))return;
          if(!mounted)return;
          // The session notifies the root before revocation completes.
          try{await widget.session.logout();}catch(_){}
        },icon:const Icon(Icons.logout),label:const Text('Sign out')),
      ]));
  }
}
class EditProfile extends StatefulWidget{
  const EditProfile({super.key,required this.user});
  final Json user;
  @override
  State<EditProfile> createState()=>_EditProfileState();
}
class _EditProfileState extends State<EditProfile>{
  final form=GlobalKey<FormState>();
  late final TextEditingController first,last,phone;
  @override
  void initState(){super.initState();first=TextEditingController(text:string(widget.user['name']));last=TextEditingController(text:string(widget.user['lastname']));phone=TextEditingController(text:string(widget.user['phone']));}
  @override
  void dispose(){first.dispose();last.dispose();phone.dispose();super.dispose();}
  String? checkName(String? s)=>s!=null&&s.trim().length>=2&&s.trim().length<=50&&RegExp(r"^[a-zA-ZÀ-ÿ\s'\-]+$").hasMatch(s.trim())?null:'Enter a valid name.';
  @override
  Widget build(BuildContext context)=>AlertDialog(title:const Text('Edit your profile'),content:SingleChildScrollView(child:Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextFormField(controller:first,maxLength:50,validator:checkName,decoration:const InputDecoration(labelText:'First name',counterText:'')),
    const SizedBox(height:8),TextFormField(controller:last,maxLength:50,validator:checkName,decoration:const InputDecoration(labelText:'Last name',counterText:'')),
    const SizedBox(height:8),TextFormField(controller:phone,maxLength:20,keyboardType:TextInputType.phone,
      validator:(s)=>s!=null&&s.trim().length>=6&&RegExp(r'^[+0-9 ()-]{6,20}$').hasMatch(s.trim())?null:'Enter a valid phone number.',
      decoration:const InputDecoration(labelText:'Phone',counterText:'')),
  ]))),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
    FilledButton(onPressed:(){if(form.currentState!.validate())Navigator.pop(context,{'name':first.text.trim(),'lastname':last.text.trim(),'phone':phone.text.trim()});},child:const Text('Save'))]);
}
class VerificationDialog extends StatefulWidget{
  const VerificationDialog({super.key});
  @override
  State<VerificationDialog> createState()=>_VerificationDialogState();
}
class _VerificationDialogState extends State<VerificationDialog>{
  final code=TextEditingController();
  @override
  void dispose(){code.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>AlertDialog(title:const Text('Verify email'),content:TextField(controller:code,keyboardType:TextInputType.number,
    autofillHints:const [AutofillHints.oneTimeCode],maxLength:6,inputFormatters:[FilteringTextInputFormatter.digitsOnly],
    decoration:const InputDecoration(labelText:'6-digit verification code'),onChanged:(_)=>setState((){})),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
      FilledButton(onPressed:RegExp(r'^\d{6}$').hasMatch(code.text)?()=>Navigator.pop(context,code.text):null,child:const Text('Verify'))]);
}
