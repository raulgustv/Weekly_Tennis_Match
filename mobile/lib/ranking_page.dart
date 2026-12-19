import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'api.dart';
import 'main.dart';
import 'models.dart';
import 'pages.dart';

class RankingPage extends StatefulWidget {
  final Api api;final Json user;
  const RankingPage({super.key,required this.api,required this.user});
  @override State<RankingPage>createState()=>_RankingPageState();
}
class _RankingPageState extends State<RankingPage>{
  int tab=0;
  bool busy=false;
  String search='';
  Future<void> result(Json match,VoidCallback reload)async{
    final controllers=List.generate(6,(_)=>TextEditingController());
    String? error;
    final payload=await showDialog<Json>(context:context,builder:(c)=>StatefulBuilder(builder:(c,set){
      Widget field(int i,String name)=>Expanded(child:TextField(controller:controllers[i],keyboardType:TextInputType.number,decoration:InputDecoration(labelText:name)));
      return AlertDialog(title:const Text('Submit ranking result'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('Enter your games first, then ${fullName(match['opponent'])}’s games. The result is final once accepted.'),
        const SizedBox(height:12),const Text('Set 1'),Row(children:[field(0,'You'),const SizedBox(width:8),field(1,'Opponent')]),
        const SizedBox(height:8),const Text('Set 2'),Row(children:[field(2,'You'),const SizedBox(width:8),field(3,'Opponent')]),
        const SizedBox(height:8),const Text('Super tie-break (only if sets are 1–1)'),Row(children:[field(4,'You'),const SizedBox(width:8),field(5,'Opponent')]),
        if(error!=null)Text(error!,style:TextStyle(color:Theme.of(c).colorScheme.error))])),
        actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:(){
          try{
            final vs=controllers.map((x)=>int.tryParse(x.text)).toList();
            if(vs.take(4).any((x)=>x==null))throw const FormatException('Enter all four set scores.');
            final p=rankingScore(matchId:id(match),mySide:str(match['mySide']),a1:vs[0]!,b1:vs[1]!,a2:vs[2]!,b2:vs[3]!,tieA:vs[4],tieB:vs[5]);
            if(obj(p['superTieBreak'])['played']==false&&(controllers[4].text.isNotEmpty||controllers[5].text.isNotEmpty))throw const FormatException('A super tie-break is only played when sets are tied.');
            Navigator.pop(c,p);
          }catch(e){set(()=>error=readable(e));}
        },child:const Text('Review result'))]);}));
    for(final c in controllers)c.dispose();
    if(payload!=null&&mounted&&await confirm(context,'Submit final result?','The ranking and NTRP may change. Check your score carefully.',button:'Submit result')){
      if(!mounted)return;
      setState(()=>busy=true);try{if(await runAction(context,()=>widget.api.post('/ranking/matches/result',payload),'Result submitted.'))reload();}finally{if(mounted)setState(()=>busy=false);}
    }
  }
  Future<void> registration(VoidCallback reload)async{
    DateTime? dob=DateTime.tryParse(str(widget.user['dateOfBirth']));
    bool read=false,accept=false;
    final payload=await showDialog<Json>(context:context,builder:(c)=>StatefulBuilder(builder:(c,set)=>AlertDialog(
      title:const Text('Join MTC Ranking'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Read the official rules before registering. You must be at least 18 years old.'),
        TextButton(onPressed:()async{
          try{final ok=await launchUrl(Uri.parse('https://res.cloudinary.com/rgustv-personal/image/upload/v1796731681/Ranking%20rules/vtfkfdvmo3lmo5z3ojso.pdf'),mode:LaunchMode.externalApplication);if(ok&&c.mounted)set(()=>read=true);}catch(_){if(c.mounted)notifyUser(c,'Could not open the rules.');}
        },child:const Text('Open official ranking rules (PDF)')),
        OutlinedButton(onPressed:()async{final now=DateTime.now();final date=await showDatePicker(context:c,initialDate:dob??DateTime(now.year-25,now.month,now.day),firstDate:DateTime(1900),lastDate:now);if(date!=null&&c.mounted)set(()=>dob=date);},child:Text(dob==null?'Date of birth':DateFormat('yyyy-MM-dd').format(dob!))),
        CheckboxListTile(value:accept,onChanged:read?(v)=>set(()=>accept=v??false):null,title:const Text('I accept the ranking rules.'))
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),FilledButton(onPressed:accept&&dob!=null?()=>Navigator.pop(c,{'acceptRankingRules':true,'dateOfBirth':DateFormat('yyyy-MM-dd').format(dob!)}):null,child:const Text('Register'))])));
    if(payload!=null&&mounted){setState(()=>busy=true);try{if(await runAction(context,()=>widget.api.post('/ranking/register',payload),'Registration updated.'))reload();}finally{if(mounted)setState(()=>busy=false);}}
  }
  Widget matchCard(Json m,VoidCallback reload,{bool current=false}){
    final side=str(m['mySide']);
    final sets=rows(m['sets']).map((s)=>side=='B'?'${s['gamesB']}–${s['gamesA']}':'${s['gamesA']}–${s['gamesB']}').join('  ·  ');
    final tie=obj(m['superTieBreak']);
    return panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[tag('Round ${m['round']}'),const Spacer(),tag(str(m['result']??m['status']))]),
      const SizedBox(height:13),Row(children:[avatar(m['opponent'],size:48),const SizedBox(width:12),Expanded(child:Text(fullName(m['opponent']),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:20)))]),
      if(sets.isNotEmpty)Padding(padding:const EdgeInsets.only(top:10),child:Text(sets+(tie['played']==true?'  ·  [${side=='B'?tie['pointsB']:tie['pointsA']}–${side=='B'?tie['pointsA']:tie['pointsB']}]':''),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:18))),
      if(current&&str(obj(m['opponent'])['phone']).isNotEmpty)TextButton.icon(onPressed:()async{
        final phone=str(obj(m['opponent'])['phone']);
        try{if(!await launchUrl(Uri(scheme:'tel',path:phone))&&mounted)notifyUser(context,'Contact number: $phone');}catch(_){if(mounted)notifyUser(context,'Contact number: $phone');}},
        icon:const Icon(Icons.phone_outlined),label:Text(str(obj(m['opponent'])['phone']))),
      if(current&&m['status']=='scheduled')FilledButton(onPressed:busy?null:()=>result(m,reload),child:const Text('Submit result'))
    ]));
  }
  @override Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.symmetric(horizontal:17),child:Row(children:[
      Expanded(child:ChoiceChip(label:const Center(child:Text('My match')),selected:tab==0,onSelected:(_)=>setState(()=>tab=0))),
      const SizedBox(width:8),Expanded(child:ChoiceChip(label:const Center(child:Text('Standings')),selected:tab==1,onSelected:(_)=>setState(()=>tab=1))),
    ])),
    Expanded(child:LoadPanel(key:ValueKey(tab),load:()=>widget.api.get(tab==0?'/ranking/me/match':'/ranking/standings'),builder:(data,reload){
      final d=obj(data),season=obj(d['season']),my=obj(d['myRanking']),match=obj(d['currentMatch']);
      if(tab==1){
        final standings=rows(d['standings']).where((r)=>fullName(r['player']).toLowerCase().contains(search.toLowerCase())).toList();
        return scrolling([heading(str(season['name'],'Ranking standings')),
          TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search players'),onChanged:(v)=>setState(()=>search=v)),
          const SizedBox(height:12),
          if(standings.isEmpty)empty('No ranking entries found.'),
          for(final row in standings)panel(padding:const EdgeInsets.all(12),child:Row(children:[
            SizedBox(width:35,child:Text('#${row['rank']??'—'}',style:const TextStyle(color:forest,fontWeight:FontWeight.w900,fontSize:18))),
            avatar(row['player']),const SizedBox(width:10),Expanded(child:Text(fullName(row['player']),style:const TextStyle(fontWeight:FontWeight.w700))),
            Text('${row['won']??0}W / ${row['lost']??0}L',style:const TextStyle(color:muted))]))]);
      }
      return scrolling([
        panel(color:forest,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(str(season['name'],'MTC Ranking'),style:const TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w800)),
          const SizedBox(height:8),Text('Your position',style:const TextStyle(color:lime)),Text(my['rank']==null?'Unranked':'#${my['rank']}',style:const TextStyle(color:Colors.white,fontSize:39,fontWeight:FontWeight.w900)),
          if(d['currentRound']!=null)Text('Round ${d['currentRound']}',style:const TextStyle(color:Colors.white)),
          if(season['roundCloseAt']!=null)Text('Closes ${dateTimeLabel(season['roundCloseAt'])}',style:const TextStyle(color:Colors.white)),
          if(my.isNotEmpty)Text('Status: ${str(my['status'])} · Penalty points: ${my['penaltyPoints']??0}',style:const TextStyle(color:lime))])),
        if(my.isEmpty&&widget.user['isVerified']==true&&obj(widget.user['rankingBan'])['active']!=true)FilledButton(onPressed:busy?null:()=>registration(reload),child:const Text('Register for ranking')),
        if(my.isNotEmpty&&my['status']=='active')OutlinedButton(onPressed:busy?null:()async{if(await confirm(context,'Withdraw from ranking?','You will lose your current position.',button:'Withdraw')&&mounted){setState(()=>busy=true);try{if(await runAction(context,()=>widget.api.post('/ranking/unregister'),'Ranking updated.'))reload();}finally{if(mounted)setState(()=>busy=false);}}},child:const Text('Withdraw')),
        heading('Current match'),if(match.isEmpty)empty('No published match assigned to you.',icon:Icons.sports_tennis)else matchCard(match,reload,current:true),
        heading('Match history'),if(rows(d['history']).isEmpty)empty('No past ranking matches.'),
        for(final m in rows(d['history']))matchCard(m,reload)
      ]);
    }))
  ]);
}
