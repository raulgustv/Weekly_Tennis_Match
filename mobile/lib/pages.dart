import 'package:flutter/material.dart';
import 'api.dart';
import 'models.dart';
import 'main.dart';
import 'ranking_page.dart';
import 'admin_page.dart';

String readable(Object e) => e is ApiError ? e.message : e is FormatException ? e.message : 'Something went wrong. Please try again.';
void notifyUser(BuildContext c,String text)=>ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text(text)));
Future<bool> runAction(BuildContext c,Future<dynamic> Function() task,String success) async {
  try { final result=await task(); if(obj(result)['ok']==false) throw ApiError(str(obj(result)['message'],'Action refused'));
    if(c.mounted)notifyUser(c,success); return true;
  }catch(e){if(c.mounted)notifyUser(c,readable(e));return false;}
}
Future<bool> confirm(BuildContext c,String title,String message,{String button='Confirm'}) async =>
  await showDialog<bool>(context:c,builder:(ctx)=>AlertDialog(title:Text(title),content:Text(message),actions:[
    TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
    FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(button))]))??false;

Widget panel({required Widget child, Color color=Colors.white,EdgeInsets padding=const EdgeInsets.all(16)})=>Container(
  margin:const EdgeInsets.only(bottom:12),padding:padding,decoration:BoxDecoration(color:color,borderRadius:BorderRadius.circular(20),border:Border.all(color:color==Colors.white?const Color(0xFFE0E6DC):color)),child:child);
Widget heading(String text)=>Padding(padding:const EdgeInsets.only(top:10,bottom:9),child:Text(text,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:19,color:ink)));
Widget tag(String text,{Color bg=const Color(0xFFE8EFE3),Color fg=forest})=>Container(
  padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),decoration:BoxDecoration(color:bg,borderRadius:BorderRadius.circular(8)),
  child:Text(text,style:TextStyle(fontSize:12,fontWeight:FontWeight.w700,color:fg)));
Widget empty(String label,{IconData icon=Icons.inbox_outlined})=>panel(child:Padding(padding:const EdgeInsets.symmetric(vertical:20),child:Column(children:[
  Icon(icon,size:35,color:muted),const SizedBox(height:12),Text(label,textAlign:TextAlign.center,style:const TextStyle(color:muted))])));
Widget avatar(dynamic data,{double size=38}) {
  final photo=str(obj(obj(data)['profilePicture'])['url']);
  final name=fullName(data);
  return CircleAvatar(radius:size/2,backgroundColor:const Color(0xFFE0EBDD),
    child:photo.startsWith('https://')?ClipOval(child:Image.network(photo,width:size,height:size,fit:BoxFit.cover,
       errorBuilder:(_,__,___)=>Text(name.isNotEmpty?name[0].toUpperCase():'?',style:const TextStyle(color:forest,fontWeight:FontWeight.bold)))):Text(name.isNotEmpty?name[0].toUpperCase():'?',style:const TextStyle(color:forest,fontWeight:FontWeight.bold)));
}
class LoadPanel extends StatefulWidget {
  final Future<dynamic> Function() load;
  final Widget Function(dynamic,VoidCallback) builder;
  const LoadPanel({super.key,required this.load,required this.builder});
  @override State<LoadPanel> createState()=>_LoadPanelState();
}
class _LoadPanelState extends State<LoadPanel>{
  late Future<dynamic> future;
  @override void initState(){super.initState();future=widget.load();}
  void reload(){if(mounted)setState(()=>future=widget.load());}
  Future<void> refreshing()async{reload();try{await future;}catch(_){}}
  @override Widget build(BuildContext context)=>FutureBuilder<dynamic>(future:future,builder:(context,snapshot){
    if(snapshot.connectionState==ConnectionState.waiting && !snapshot.hasData)return const Center(child:CircularProgressIndicator());
    if(snapshot.hasError)return Center(child:Padding(padding:const EdgeInsets.all(22),child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Icon(Icons.cloud_off_outlined,size:40,color:muted),const SizedBox(height:10),Text(readable(snapshot.error!),textAlign:TextAlign.center),const SizedBox(height:10),OutlinedButton(onPressed:reload,child:const Text('Retry'))])));
    return RefreshIndicator(onRefresh:refreshing,child:widget.builder(snapshot.data,reload));
  });
}
ListView scrolling(List<Widget> children)=>ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.fromLTRB(17,8,17,25),children:children);

class HomeShell extends StatefulWidget {
  final Api api;final Json user;
  final Future<void> Function() onUserChanged,onLogout;
  const HomeShell({super.key,required this.api,required this.user,required this.onUserChanged,required this.onLogout});
  @override State<HomeShell> createState()=>_HomeShellState();
}
class _HomeShellState extends State<HomeShell> {
  int tab=0;
  @override Widget build(BuildContext context){
    final user=widget.user;
    final manage=['admin','booker'].contains(user['role']);
    final destinations=<NavigationDestination>[
      const NavigationDestination(icon:Icon(Icons.sports_tennis),label:'Games'),
      const NavigationDestination(icon:Icon(Icons.leaderboard_outlined),label:'Ranking'),
      const NavigationDestination(icon:Icon(Icons.account_balance_wallet_outlined),label:'Wallet'),
      const NavigationDestination(icon:Icon(Icons.person_outline),label:'Profile'),
      if(manage)const NavigationDestination(icon:Icon(Icons.admin_panel_settings_outlined),label:'Manage')
    ];
    if(tab>=destinations.length)tab=0;
    final pages=<Widget>[
      GamesPage(api:widget.api,user:user,onChange:widget.onUserChanged),
      RankingPage(api:widget.api,user:user),
      WalletPage(api:widget.api,onChange:widget.onUserChanged),
      ProfilePage(api:widget.api,user:user,onChange:widget.onUserChanged,onLogout:widget.onLogout),
      if(manage)AdminPage(api:widget.api,user:user)
    ];
    return Scaffold(appBar:AppBar(title:const Row(children:[Icon(Icons.sports_tennis_rounded,color:forest),SizedBox(width:8),
      Text('MTC',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:1.6,color:forest))]),
      actions:[IconButton(tooltip:'Notifications',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>NotificationsPage(api:widget.api))),icon:const Icon(Icons.notifications_none_rounded))]),
      body:SafeArea(top:false,child:pages[tab]),bottomNavigationBar:NavigationBar(selectedIndex:tab,destinations:destinations,onDestinationSelected:(i)=>setState(()=>tab=i)));
  }
}

class GamesPage extends StatefulWidget{
  final Api api;final Json user;final Future<void> Function() onChange;
  const GamesPage({super.key,required this.api,required this.user,required this.onChange});
  @override State<GamesPage>createState()=>_GamesPageState();
}
class _GamesPageState extends State<GamesPage>{
  bool mine=false;
  @override Widget build(BuildContext context)=>LoadPanel(key:ValueKey(mine),load:()=>widget.api.get(mine?'/match/view-all':'/match/view-open-match'),builder:(data,reload){
    final uid=id(widget.user);
    final games=rows(data).map(Game.new).where((g)=>!mine||g.joined(uid)||g.waiting(uid)).toList();
    games.sort((a,b)=>mine?str(b.raw['date']).compareTo(str(a.raw['date'])):str(a.raw['date']).compareTo(str(b.raw['date'])));
    return scrolling([
      panel(color:forest,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Hello, ${str(widget.user['name'],'player')}',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:27,color:Colors.white)),
        const SizedBox(height:7),const Text('Find your next doubles game.',style:TextStyle(color:lime,fontSize:15)),
        const SizedBox(height:18),Row(children:[Expanded(child:Text('NTRP  ${widget.user['ntrplvl']??'—'}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700))),
          Text('Wallet  ${euro(widget.user['walletBalance'])}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w700))]) ])),
      Row(children:[Expanded(child:ChoiceChip(label:const Center(child:Text('Discover')),selected:!mine,onSelected:(_)=>setState(()=>mine=false))),
        const SizedBox(width:8),Expanded(child:ChoiceChip(label:const Center(child:Text('My games')),selected:mine,onSelected:(_)=>setState(()=>mine=true)))]),
      heading(mine?'Your matches':'Upcoming games'),
      if(games.isEmpty)empty(mine?'You have not joined any games yet.':'No games available right now.',icon:Icons.sports_tennis),
      for(final g in games)GameCard(game:g,uid:uid,onTap:()async{
        await Navigator.push(context,MaterialPageRoute(builder:(_)=>GameDetail(api:widget.api,user:widget.user,matchId:g.key)));
        if(mounted){reload();try{await widget.onChange();}catch(_){}}
      }),
    ]);
  });
}
class GameCard extends StatelessWidget{
  final Game game;final String uid;final VoidCallback onTap;
  const GameCard({super.key,required this.game,required this.uid,required this.onTap});
  @override Widget build(BuildContext context)=>InkWell(onTap:onTap,borderRadius:BorderRadius.circular(20),child:panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[tag(game.status,bg:game.status=='Open'?lime:const Color(0xFFE6ECE4)),const Spacer(),
      if(game.joined(uid))tag('Joined') else if(game.waiting(uid))tag('Backup')]),
    const SizedBox(height:12),Text(game.venue,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w800,color:ink)),
    const SizedBox(height:5),Text('${game.day} · ${game.times}',style:const TextStyle(color:muted)),
    if(game.surfaces.isNotEmpty)Text(game.surfaces,style:const TextStyle(color:muted)),
    const SizedBox(height:15),LinearProgressIndicator(value:game.capacity>0?(game.players.length/game.capacity).clamp(0,1).toDouble():0,backgroundColor:const Color(0xFFE4EBE1),borderRadius:BorderRadius.circular(5),minHeight:6),
    const SizedBox(height:10),Row(children:[Expanded(child:Text('${game.players.length}/${game.capacity} players',style:const TextStyle(fontWeight:FontWeight.w600))),
      if(game.pricePerPlayer!=null)Text(euro(game.pricePerPlayer),style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800,color:forest)),const Icon(Icons.chevron_right_rounded,color:muted)])
  ])));
}

class GameDetail extends StatefulWidget{
  final Api api;final Json user;final String matchId;
  const GameDetail({super.key,required this.api,required this.user,required this.matchId});
  @override State<GameDetail>createState()=>_GameDetailState();
}
class _GameDetailState extends State<GameDetail>{
  bool busy=false;
  Future<void> act(Future<dynamic> Function() task,String message,VoidCallback reload)async{
    if(busy)return;
    setState(()=>busy=true);try{if(await runAction(context,task,message))reload();}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> join(Game game,bool backup,VoidCallback reload)async{
    final methods=game.methods.where((m)=>m['type']!='wallet'||game.walletAllowed).toList();
    if(methods.isEmpty){notifyUser(context,'No payment method available.');return;}
    final freshUser=obj(obj(await widget.api.get('/user/auth'))['user']);
    final balance=number(freshUser['walletBalance']);
    if(!mounted)return;
    String? method;
    final selected=await showModalBottomSheet<String>(context:context,isScrollControlled:true,builder:(c)=>StatefulBuilder(builder:(c,setModal)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      Text(backup?'Join backup list':'Join game',style:const TextStyle(fontWeight:FontWeight.w800,fontSize:25)),
      if(game.pricePerPlayer!=null)Text('${euro(game.pricePerPlayer)} per player'),
      if(backup)const Text('Wallet funds will be held. If promoted, your place is confirmed automatically.'),
      const SizedBox(height:13),
      for(final m in methods)RadioListTile<String>(value:str(m['type']),groupValue:method,
        onChanged:m['type']=='wallet'&&balance<(game.pricePerPlayer??double.infinity)?null:(v)=>setModal(()=>method=v),
        title:Text(str(m['type']).toUpperCase()),subtitle:Text(m['type']=='wallet'?'Available: ${euro(balance)}':str(m['value']))),
      FilledButton(onPressed:method==null?null:()=>Navigator.pop(c,method),child:Text(backup?'Confirm backup':'Confirm place'))
    ])))));
    if(selected!=null&&mounted)await act(()=>widget.api.post('/match/join/${game.key}',{'asBackup':backup,'paymentMethod':selected}),'Join request accepted. Check your place below.',reload);
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Game details')),body:LoadPanel(load:()=>widget.api.get('/match/view-match/${widget.matchId}'),builder:(data,reload){
    final g=Game(obj(data)),uid=id(widget.user);
    final isAdmin=widget.user['role']=='admin',isBooker=widget.user['role']=='booker'&&g.booker==uid;
    final canManage=isAdmin||isBooker;
    return scrolling([
      panel(color:forest,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        tag(g.status,bg:lime),const SizedBox(height:14),
        Text(g.venue,style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:27)),const SizedBox(height:7),
        Text('${g.day} · ${g.times}',style:const TextStyle(color:Colors.white)),
        if(g.address.isNotEmpty)Text(g.address,style:const TextStyle(color:lime)),
        const SizedBox(height:17),Text(g.pricePerPlayer==null?'Price unavailable':'${euro(g.pricePerPlayer)} per player',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w800,fontSize:21))])),
      if(widget.user['isVerified']!=true)panel(child:const Text('Verify your account from Profile to join a game.')),
      if(g.canJoin(uid)||g.canBackup(uid))FilledButton(onPressed:busy||widget.user['isVerified']!=true?null:()async{
        try{await join(g,g.canBackup(uid),reload);}catch(e){if(mounted)notifyUser(context,readable(e));}},child:Text(g.canBackup(uid)?'Join backup list':'Join game')),
      if((g.joined(uid)||g.waiting(uid))&&['Open','Full','Ready'].contains(g.status))OutlinedButton(onPressed:busy?null:()async{
        if(await confirm(context,'Leave this game?','The server will apply the cancellation and refund rules.',button:'Leave game')){if(mounted)await act(()=>widget.api.post('/match/leave/${g.key}'),'Game updated.',reload);}},child:Text(g.waiting(uid)?'Leave backup list':'Leave game')),
      heading('Players · ${g.players.length}/${g.capacity}'),
      for(final p in g.players)panel(padding:const EdgeInsets.all(12),child:Row(children:[avatar(p['user']),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(fullName(p['user']),style:const TextStyle(fontWeight:FontWeight.w700)),Text('NTRP ${obj(p['user'])['ntrplvl']??'—'}',style:const TextStyle(color:muted)),
        if(id(p['user'])==uid||canManage)Text('${str(obj(p['payment'])['method'])} · ${str(obj(p['payment'])['status'])}') ])),
        if(canManage&&!g.closed&&id(p['user'])!=g.booker)PopupMenuButton<String>(onSelected:(value)async{
          if(value=='payment'&&await confirm(context,'Change payment status?','Toggle the current payment state according to the server.')){if(mounted)await act(()=>widget.api.put('/admin/payment/${g.key}/${id(p['user'])}'),'Payment updated.',reload);}
          if(value=='remove'&&await confirm(context,'Remove player?','The server will apply the match and refund rules.',button:'Remove')){if(mounted)await act(()=>widget.api.post('/admin/remove-player/${g.key}/${id(p['user'])}'),'Player removed.',reload);}
        },itemBuilder:(_)=>const[PopupMenuItem(value:'payment',child:Text('Toggle payment')),PopupMenuItem(value:'remove',child:Text('Remove player'))])
      ])),
      heading('Backup list · ${g.backups.length}/${g.backupCapacity}'),
      if(g.backups.isEmpty)empty('No backups'),
      for(final p in g.backups)panel(child:Row(children:[avatar(p['user']),const SizedBox(width:10),Expanded(child:Text(fullName(p['user']))),tag(str(p['status'],'waiting'))])),
      if(g.pairs.isNotEmpty)heading('Court assignments'),
      for(final p in g.pairs)panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Round ${p['round']} · Court ${p['court']}',style:const TextStyle(fontWeight:FontWeight.w700)),
        if(p['hasBye']==true)Text('Bye: ${fullName(p['byePlayer'])}')else ...[
          Text('${fullName(obj(p['teamA'])['player1'])} & ${fullName(obj(p['teamA'])['player2'])}'),
          const Text('vs',style:TextStyle(color:muted)),
          Text('${fullName(obj(p['teamB'])['player1'])} & ${fullName(obj(p['teamB'])['player2'])}')]])),
      if(canManage)heading('Manage game'),
      if(canManage&&['Full','Ready'].contains(g.status))OutlinedButton(onPressed:busy?null:()async{
        if(await confirm(context,'Generate court assignments?','Server pair generation may replace existing assignments.')){if(mounted)await act(()=>widget.api.post('/match/generate/${g.key}'),'Assignments updated.',reload);}},child:const Text('Generate pairs')),
      if(canManage&&g.manageable)OutlinedButton(onPressed:busy?null:()async{
        if(await confirm(context,'Cancel game?','The cancellation may affect every joined player.',button:'Cancel game')){if(mounted)await act(()=>widget.api.post('/match/update-status/${g.key}',{'status':'Cancelled'}),'Status updated.',reload);}},child:const Text('Cancel game'))
    ]);
  }));
}

class WalletPage extends StatefulWidget{
  final Api api;final Future<void> Function() onChange;
  const WalletPage({super.key,required this.api,required this.onChange});
  @override State<WalletPage>createState()=>_WalletPageState();
}
class _WalletPageState extends State<WalletPage>{
  bool busy=false;
  Future<dynamic> load()async {
    final results=await Future.wait([widget.api.get('/profile/wallet-balance'),widget.api.get('/wallet/user/funds')]);
    return {'balance':results[0], 'transactions':results[1]};
  }
  Future<void> add(VoidCallback reload) async {
    final amount=TextEditingController();String method='bizum';String? err;
    final payload=await showDialog<Json>(context:context,builder:(c)=>StatefulBuilder(builder:(c,set)=>AlertDialog(title:const Text('Request funds'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      const Text('This creates a payment request, not an instant deposit. An admin must confirm it.'),
      const SizedBox(height:12),TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:'Amount (€)',errorText:err)),
      const SizedBox(height:10),DropdownButtonFormField<String>(value:method,decoration:const InputDecoration(labelText:'Payment method'),items:['bizum','revolut','paypal','cash'].map((m)=>DropdownMenuItem(value:m,child:Text(m))).toList(),onChanged:(v)=>set(()=>method=v??method))
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:(){
      final n=double.tryParse(amount.text.replaceAll(',','.'));if(n==null||!n.isFinite||n<=0||n>200){set(()=>err='Enter €0.01–€200.00');return;}
      Navigator.pop(c,{'amount':(n*100).round()/100,'method':method});
    },child:const Text('Request'))])));
    amount.dispose();
    if(payload==null||!mounted)return;
    setState(()=>busy=true);try{if(await runAction(context,()=>widget.api.post('/wallet',payload),'Request sent. Awaiting admin approval.')){reload();try{await widget.onChange();}catch(_){}}}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>LoadPanel(load:load,builder:(data,reload){
    final d=obj(data),b=d['balance'];final balance=b is num?b:obj(b)['walletBalance']??obj(b)['balance'];
    final transactions=rows(d['transactions'])..sort((a,b)=>str(b['createdAt']).compareTo(str(a['createdAt'])));
    return scrolling([
      heading('Your wallet'),
      panel(color:forest,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Available balance',style:TextStyle(color:lime,fontSize:16)),const SizedBox(height:7),
        Text(balance==null?'—':euro(balance),style:const TextStyle(color:Colors.white,fontWeight:FontWeight.w900,fontSize:43)),
        const SizedBox(height:12),FilledButton(style:FilledButton.styleFrom(backgroundColor:lime,foregroundColor:forest),onPressed:busy?null:()=>add(reload),child:const Text('Add funds'))])),
      heading('Transactions'),if(transactions.isEmpty)empty('No wallet transactions.'),
      for(final t in transactions)panel(child:Row(children:[const Icon(Icons.receipt_long_outlined,color:forest),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(str(t['type']).replaceAll('_',' '),style:const TextStyle(fontWeight:FontWeight.w700)),Text('${str(t['method'])} · ${dayLabel(t['createdAt'])}',style:const TextStyle(color:muted,fontSize:12)),
        if(str(t['note']).isNotEmpty)Text(str(t['note']))])),Column(crossAxisAlignment:CrossAxisAlignment.end,children:[Text(euro(t['amount']),style:const TextStyle(fontWeight:FontWeight.w800,color:forest)),tag(str(t['status']))])]))
    ]);
  });
}

class ProfilePage extends StatefulWidget{
  final Api api;final Json user;final Future<void> Function() onChange,onLogout;
  const ProfilePage({super.key,required this.api,required this.user,required this.onChange,required this.onLogout});
  @override State<ProfilePage>createState()=>_ProfilePageState();
}
class _ProfilePageState extends State<ProfilePage>{
  bool busy=false;
  Future<void> verify(VoidCallback reload)async{
    final code=TextEditingController();
    final value=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:const Text('Verify email'),content:TextField(controller:code,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Verification code')),actions:[
      TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),
      FilledButton(onPressed:()=>Navigator.pop(c,code.text.trim()),child:const Text('Verify'))]));
    code.dispose();
    if(value!=null&&value.isNotEmpty&&mounted){if(await runAction(context,()=>widget.api.post('/user/verification',{'code':value}),'Account verified.')){await widget.onChange();reload();}}
  }
  Future<void> edit(Json user,VoidCallback reload)async{
    final name=TextEditingController(text:str(user['name'])),last=TextEditingController(text:str(user['lastname'])),phone=TextEditingController(text:str(user['phone']));
    final payload=await showDialog<Json>(context:context,builder:(c)=>AlertDialog(title:const Text('Edit profile'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:name,decoration:const InputDecoration(labelText:'First name')),const SizedBox(height:8),
      TextField(controller:last,decoration:const InputDecoration(labelText:'Last name')),const SizedBox(height:8),
      TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone'))])),actions:[
      TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:(){if(name.text.trim().isNotEmpty&&last.text.trim().isNotEmpty)Navigator.pop(c,{'name':name.text.trim(),'lastname':last.text.trim(),'phone':phone.text.trim()});},child:const Text('Save'))]));
    name.dispose();last.dispose();phone.dispose();
    if(payload!=null&&mounted){if(await runAction(context,()=>widget.api.put('/profile/update',payload),'Profile saved.')){await widget.onChange();reload();}}
  }
  @override Widget build(BuildContext context)=>LoadPanel(load:()=>widget.api.get('/profile'),builder:(data,reload){
    final u=obj(data);final history=rows(u['adjustmentHistory']).reversed.toList();
    return scrolling([
      panel(color:forest,child:Row(children:[avatar(u,size:64),const SizedBox(width:15),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(fullName(u),style:const TextStyle(fontSize:24,fontWeight:FontWeight.w800,color:Colors.white)),
        Text(str(u['email']),style:const TextStyle(color:Colors.white)),const SizedBox(height:6),tag('NTRP ${u['ntrplvl']??'—'}',bg:lime)]))])),
      if(u['isVerified']!=true)panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        heading('Verify your account'),const Text('Use the code sent to your email.'),
        FilledButton(onPressed:()=>verify(reload),child:const Text('Enter code')),
        TextButton(onPressed:busy?null:()async{setState(()=>busy=true);try{await runAction(context,()=>widget.api.post('/user/resend-verification'),'Code requested.');}finally{if(mounted)setState(()=>busy=false);}},child:const Text('Resend code'))])),
      panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[heading('Personal details'),Text('Phone: ${str(u['phone'],'—')}'),Text('Country: ${str(u['country'],'—')}'),Text('Role: ${str(u['role'])}'),TextButton(onPressed:()=>edit(u,reload),child:const Text('Edit profile'))])),
      heading('NTRP history'),if(history.isEmpty)empty('No NTRP adjustments yet.'),
      for(final h in history.take(10))panel(child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(str(h['reason']),style:const TextStyle(fontWeight:FontWeight.w700)),Text(dayLabel(h['at']))])),
        Text('${number(h['change'])>=0?'+':''}${number(h['change']).toStringAsFixed(2)}',style:const TextStyle(color:forest,fontWeight:FontWeight.bold))])),
      OutlinedButton(onPressed:()=>openWeb(context,'/help'),child:const Text('Help centre')),
      OutlinedButton(onPressed:()=>openWeb(context,'/terms-and-conditions'),child:const Text('Terms and conditions')),
      OutlinedButton(onPressed:()=>openWeb(context,'/profile'),child:const Text('Account settings / deletion')),
      FilledButton(onPressed:()async{if(await confirm(context,'Sign out?','Your account will remain active.',button:'Sign out'))await widget.onLogout();},child:const Text('Sign out'))
    ]);
  });
}

class NotificationsPage extends StatelessWidget{
  final Api api;const NotificationsPage({super.key,required this.api});
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Notifications')),body:LoadPanel(load:()=>api.get('/notifications'),builder:(data,reload){
    final items=rows(data);final unseen=items.where((n)=>n['seen']!=true).map(id).where((s)=>s.isNotEmpty).toList();
    return scrolling([
      if(unseen.isNotEmpty)Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()async{if(await runAction(context,()=>api.post('/notifications/seen',{'ids':unseen}),'Notifications marked as read.'))reload();},child:const Text('Mark all as read'))),
      if(items.isEmpty)empty('You are all caught up.',icon:Icons.notifications_none),
      for(final n in items)panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Expanded(child:Text(str(n['title']),style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold))),if(n['seen']!=true)tag('New',bg:lime)]),const SizedBox(height:6),Text(str(n['description'])),const SizedBox(height:8),Text(dayLabel(n['createdAt']),style:const TextStyle(color:muted))]))
    ]);
  }));
}
