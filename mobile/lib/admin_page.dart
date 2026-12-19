import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'api.dart';
import 'main.dart';
import 'models.dart';
import 'pages.dart';

class AdminPage extends StatefulWidget {
  final Api api;final Json user;
  const AdminPage({super.key,required this.api,required this.user});
  @override State<AdminPage>createState()=>_AdminPageState();
}
class _AdminPageState extends State<AdminPage>{
  int tab=0;
  bool busy=false;
  String search='';
  Future<void> perform(Future<dynamic> Function() task,String message,VoidCallback reload)async{
    if(busy)return;
    setState(()=>busy=true);try{if(await runAction(context,task,message))reload();}finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> note(Json player,VoidCallback reload)async{
    final controller=TextEditingController();
    final value=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:Text('Add note · ${fullName(player)}'),content:TextField(controller:controller,maxLines:3,decoration:const InputDecoration(labelText:'Internal note')),actions:[
      TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),
      FilledButton(onPressed:()=>Navigator.pop(c,controller.text.trim()),child:const Text('Save note'))]));
    controller.dispose();
    if(value!=null&&value.isNotEmpty&&mounted)await perform(()=>widget.api.post('/user/${id(player)}',{'note':value}),'Note added.',reload);
  }
  Future<void> ntrp(Json player,VoidCallback reload)async{
    final controller=TextEditingController(text:str(player['ntrplvl']));
    final raw=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:Text('Adjust NTRP · ${fullName(player)}'),content:TextField(controller:controller,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'New NTRP (1–5)')),actions:[
      TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,controller.text),child:const Text('Update'))]));
    controller.dispose();
    final level=double.tryParse(raw??'');
    if(raw==null||!mounted)return;
    if(level==null||!level.isFinite||level<1||level>5){notifyUser(context,'NTRP must be between 1 and 5.');return;}
    await perform(()=>widget.api.post('/admin/adjust-ntrp/${id(player)}',{'newLevel':level}),'NTRP updated.',reload);
  }
  Future<void> reject(Json tx,VoidCallback reload)async{
    final note=TextEditingController();
    final reason=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:const Text('Reject deposit'),content:TextField(controller:note,decoration:const InputDecoration(labelText:'Reason'),maxLines:2),actions:[
      TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,note.text.trim()),child:const Text('Reject'))]));
    note.dispose();
    if(reason!=null&&reason.isNotEmpty&&mounted)await perform(()=>widget.api.post('/wallet/reject/${id(tx)}',{'note':reason}),'Deposit rejected.',reload);
  }
  @override Widget build(BuildContext context){
    final admin=widget.user['role']=='admin';
    final tabs=admin?['Games','Players','Deposits','Ranking']:['Games'];
    if(tab>=tabs.length)tab=0;
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Padding(padding:const EdgeInsets.fromLTRB(17,0,17,6),child:Text(admin?'Administration':'Booker tools',style:const TextStyle(fontWeight:FontWeight.w900,fontSize:26,color:ink))),
      if(admin)Padding(padding:const EdgeInsets.symmetric(horizontal:17),child:Wrap(spacing:6,children:[for(var i=0;i<tabs.length;i++)ChoiceChip(label:Text(tabs[i]),selected:tab==i,onSelected:(_)=>setState((){tab=i;search='';}))])),
      Expanded(child:LoadPanel(key:ValueKey(tab),load:()=>widget.api.get(['/match/view-all','/user/all-users','/wallet/pending','/season'][tab]),builder:(data,reload){
        if(tab==0){
          final games=rows(data).map(Game.new).where((g)=>admin||g.booker==id(widget.user)).toList()..sort((a,b)=>str(b.raw['date']).compareTo(str(a.raw['date'])));
          return scrolling([FilledButton.icon(onPressed:widget.user['isVerified']==true?()async{
            await Navigator.push(context,MaterialPageRoute(builder:(_)=>NewGamePage(api:widget.api)));if(mounted)reload();
          }:null,icon:const Icon(Icons.add),label:const Text('Create game')),
          if(games.isEmpty)empty('No games to manage.'),
          for(final g in games)GameCard(game:g,uid:id(widget.user),onTap:()async{await Navigator.push(context,MaterialPageRoute(builder:(_)=>GameDetail(api:widget.api,user:widget.user,matchId:g.key)));if(mounted)reload();})]);
        }
        if(tab==1){
          final users=rows(data).where((p)=>fullName(p).toLowerCase().contains(search.toLowerCase())).toList();
          return scrolling([TextField(onChanged:(v)=>setState(()=>search=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search players')),const SizedBox(height:12),if(users.isEmpty)empty('No players found.'),
            for(final p in users)panel(child:Row(children:[avatar(p),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(fullName(p),style:const TextStyle(fontWeight:FontWeight.w700)),Text('NTRP ${p['ntrplvl']??'—'} · ${p['role']}',style:const TextStyle(color:muted)),tag(p['isActive']==true?'Active':'Inactive')])),
              if(id(p)!=id(widget.user))PopupMenuButton<String>(onSelected:(v)async{
                if(v=='note')await note(p,reload);
                if(v=='ntrp')await ntrp(p,reload);
                if(v=='active'&&await confirm(context,'Change player activation?',p['isActive']==true?'Deactivate ${fullName(p)}?':'Reactivate ${fullName(p)}?')&&mounted)await perform(()=>widget.api.post('/admin/player-activation/${id(p)}'),'Player updated.',reload);
              },itemBuilder:(_)=>[const PopupMenuItem(value:'note',child:Text('Add note')),const PopupMenuItem(value:'ntrp',child:Text('Adjust NTRP')),PopupMenuItem(value:'active',child:Text(p['isActive']==true?'Deactivate':'Reactivate'))])]))]);
        }
        if(tab==2){
          final tx=rows(data);
          return scrolling([heading('Pending deposits'),if(tx.isEmpty)empty('No pending deposits assigned to you.'),
          for(final t in tx)panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Row(children:[Expanded(child:Text(fullName(t['user']),style:const TextStyle(fontSize:19,fontWeight:FontWeight.w800))),Text(euro(t['amount']),style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold,color:forest))]),
            Text('${str(t['method'])} · ${dateTimeLabel(t['createdAt'])}',style:const TextStyle(color:muted)),
            const SizedBox(height:12),Row(children:[Expanded(child:OutlinedButton(onPressed:busy?null:()=>reject(t,reload),child:const Text('Reject'))),const SizedBox(width:8),
              Expanded(child:FilledButton(onPressed:busy?null:()async{if(await confirm(context,'Confirm deposit?','Only confirm after verifying receipt of ${euro(t['amount'])}.',button:'Confirm received')&&mounted)await perform(()=>widget.api.post('/wallet/confirm/${id(t)}',{'note':''}),'Deposit confirmed.',reload);},child:const Text('Confirm')))])]))]);
        }
        final seasons=data is List?rows(data):rows(obj(data)['seasons']);
        return scrolling([heading('Ranking seasons'),if(seasons.isEmpty)empty('No seasons found.'),
          for(final s in seasons)panel(child:ListTile(contentPadding:EdgeInsets.zero,title:Text(str(s['name']),style:const TextStyle(fontWeight:FontWeight.bold)),subtitle:Text(str(s['status'])),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>RoundsPage(api:widget.api,season:s))))) ]);
      }))
    ]);
  }
}

class NewGamePage extends StatefulWidget{
  final Api api;const NewGamePage({super.key,required this.api});
  @override State<NewGamePage>createState()=>_NewGamePageState();
}
class _NewGamePageState extends State<NewGamePage>{
  Json? venue;
  DateTime? day;
  TimeOfDay start=const TimeOfDay(hour:18,minute:0),end=const TimeOfDay(hour:20,minute:0);
  final prices=<int,TextEditingController>{};
  final payment=TextEditingController();
  String method='bizum';bool busy=false;
  String time(TimeOfDay t)=>'${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';
  @override void dispose(){for(final c in prices.values)c.dispose();payment.dispose();super.dispose();}
  Future<void> save()async{
    if(busy)return;
    if(venue==null||day==null||prices.isEmpty||payment.text.trim().isEmpty||time(end).compareTo(time(start))<=0){notifyUser(context,'Choose venue, date, courts, valid times and payment instructions.');return;}
    final courts=<Json>[];
    for(final e in prices.entries){final cost=double.tryParse(e.value.text.replaceAll(',','.'));if(cost==null||!cost.isFinite||cost<0){notifyUser(context,'Enter a valid price for court ${e.key}.');return;}courts.add({'courtNumber':e.key,'price':cost});}
    if(!await confirm(context,'Create game?','The booker will automatically be added and the server may send notifications.',button:'Create'))return;
    if(!mounted)return;
    setState(()=>busy=true);
    try{if(await runAction(context,()=>widget.api.post('/match/new',{
      'locationSlug':venue!['slug'],'date':DateFormat('yyyy-MM-dd').format(day!),'startTime':time(start),'endTime':time(end),'courts':courts,
      'paymentMethods':[{'type':method,'value':payment.text.trim()}]}),'Game created.')&&mounted)Navigator.pop(context);}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Create game')),body:LoadPanel(load:()=>widget.api.get('/location/view-all'),builder:(data,reload){
    final locations=rows(data).where((l)=>l['active']!=false).toList();
    return scrolling([
      heading('Venue and time'),
      DropdownButtonFormField<String>(value:venue==null?null:id(venue),isExpanded:true,decoration:const InputDecoration(labelText:'Venue'),
        items:locations.map((l)=>DropdownMenuItem(value:id(l),child:Text(str(l['name']),overflow:TextOverflow.ellipsis))).toList(),
        onChanged:(v)=>setState((){for(final c in prices.values)c.dispose();prices.clear();venue=locations.firstWhere((l)=>id(l)==v); })),
      const SizedBox(height:10),OutlinedButton(onPressed:()async{final now=DateTime.now();final value=await showDatePicker(context:context,initialDate:day??now,firstDate:DateTime(now.year,now.month,now.day),lastDate:now.add(const Duration(days:365)));if(value!=null&&mounted)setState(()=>day=value);},child:Text(day==null?'Select date':dayLabel(day!.toIso8601String()))),
      Row(children:[Expanded(child:OutlinedButton(onPressed:()async{final t=await showTimePicker(context:context,initialTime:start);if(t!=null&&mounted)setState(()=>start=t);},child:Text('Start ${time(start)}'))),
        const SizedBox(width:8),Expanded(child:OutlinedButton(onPressed:()async{final t=await showTimePicker(context:context,initialTime:end);if(t!=null&&mounted)setState(()=>end=t);},child:Text('End ${time(end)}')))]),
      heading('Courts and prices'),
      if(venue==null)empty('Choose a venue first.'),
      for(final c in rows(venue?['courts']).where((c)=>c['active']!=false))panel(child:Column(children:[
        CheckboxListTile(contentPadding:EdgeInsets.zero,value:prices.containsKey(number(c['number']).toInt()),title:Text('Court ${c['number']} · ${str(c['surface'])}'),onChanged:(v)=>setState((){final n=number(c['number']).toInt();if(v==true)prices[n]=TextEditingController();else prices.remove(n)?.dispose();})),
        if(prices.containsKey(number(c['number']).toInt()))TextField(controller:prices[number(c['number']).toInt()],keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'Total court price (€)'))])),
      heading('Payment'),
      DropdownButtonFormField<String>(value:method,decoration:const InputDecoration(labelText:'Method'),items:['bizum','revolut','paypal','cash'].map((m)=>DropdownMenuItem(value:m,child:Text(m))).toList(),onChanged:(v)=>setState(()=>method=v??method)),
      const SizedBox(height:10),TextField(controller:payment,decoration:const InputDecoration(labelText:'Payment instructions')),
      const SizedBox(height:16),FilledButton(onPressed:busy?null:save,child:Text(busy?'Creating…':'Create game'))
    ]);
  }));
}

class RoundsPage extends StatefulWidget{
  final Api api;final Json season;const RoundsPage({super.key,required this.api,required this.season});
  @override State<RoundsPage>createState()=>_RoundsPageState();
}
class _RoundsPageState extends State<RoundsPage>{
  bool busy=false;int? selected;
  Future<void> action(String path,Json body,String title,String message,VoidCallback reload)async{
    if(busy||!await confirm(context,title,message)||!mounted)return;
    setState(()=>busy=true);try{if(await runAction(context,()=>widget.api.post(path,body),'Round updated.')){setState(()=>selected=null);reload();}}finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context){
    final sid=id(widget.season);
    return Scaffold(appBar:AppBar(title:Text(str(widget.season['name']))),body:LoadPanel(key:ValueKey(selected),load:()=>widget.api.get('/ranking/rounds/$sid${selected==null?'':'?round=$selected'}'),builder:(data,reload){
      final d=obj(data),season=obj(d['season']),rounds=rows(d['rounds']),matches=rows(d['matches']);
      final pending=d['pendingRound'],open=d['openRound'];
      int? roundNum(dynamic raw)=>raw is num?raw.toInt():int.tryParse(str(obj(raw)['round']));
      final pendingNumber=roundNum(pending);
      return scrolling([
        panel(color:forest,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(str(season['name']),style:const TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w800)),Text('Status: ${str(season['status'])}',style:const TextStyle(color:lime)),Text('Open round: ${roundNum(open)??'—'}',style:const TextStyle(color:Colors.white))])),
        if(rounds.isNotEmpty)DropdownButtonFormField<int>(isExpanded:true,value:number(d['selectedRound']).toInt(),decoration:const InputDecoration(labelText:'Round'),items:rounds.map((r)=>DropdownMenuItem(value:number(r['round']).toInt(),child:Text('Round ${r['round']} · ${r['published']==true?'Published':'Proposal'}'))).toList(),onChanged:(v)=>setState(()=>selected=v)),
        if(season['status']=='active')...[
          if(pendingNumber==null&&open==null)FilledButton(onPressed:busy?null:()=>action('/ranking/rounds/propose',{'seasonId':sid},'Propose next round?','The pairing algorithm runs on the server.',reload),child:const Text('Generate proposal')),
          if(pendingNumber!=null)...[
            FilledButton(onPressed:busy?null:()=>action('/ranking/rounds/publish',{'seasonId':sid,'round':pendingNumber},'Publish round $pendingNumber?','Players will see their assigned matches.',reload),child:const Text('Publish proposal')),
            OutlinedButton(onPressed:busy?null:()=>action('/ranking/rounds/discard',{'seasonId':sid,'round':pendingNumber},'Discard proposal?','Unpublished pairs will be deleted.',reload),child:const Text('Discard proposal'))],
          if(open!=null)OutlinedButton(onPressed:busy?null:()=>action('/ranking/rounds/close',{'seasonId':sid},'Close round now?','Pending results will be resolved according to server rules.',reload),child:const Text('Close round now'))
        ],
        heading('Matches'),if(matches.isEmpty)empty('No matches in this round.'),
        for(final m in matches)panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[tag(str(m['status'])),const SizedBox(height:8),Text('${fullName(m['playerA'])}  vs  ${fullName(m['playerB'])}',style:const TextStyle(fontWeight:FontWeight.w700)),
          Text(rows(m['sets']).map((s)=>'${s['gamesA']}–${s['gamesB']}').join(' · '))]))
      ]);
    }));
  }
}
