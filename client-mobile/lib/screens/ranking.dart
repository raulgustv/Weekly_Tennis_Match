import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/links.dart';
import '../widgets/design.dart';

class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key,required this.session});
  final Session session;
  @override
  State<RankingScreen> createState()=>_RankingScreenState();
}
class _RankingScreenState extends State<RankingScreen>{
  int tab=0;
  bool busy=false;
  Future<Json> load()async{
    final selectedTab=tab;
    final path=switch(selectedTab){0=>'/ranking/me/match',1=>'/ranking/standings',2=>'/ranking/matches',_=>'/ranking/registered'};
    final result=object(await widget.session.request('GET',path));
    if(selectedTab==0){
      final upcoming=object(await widget.session.request('GET','/season/upcoming'));
      return {...result,'upcoming':upcoming['season']};
    }
    return result;
  }
  Future<void> report(Json match,Future<void> Function() refresh)async{
    if(busy)return;
    setState(()=>busy=true);
    try{
      final current=object(object(await widget.session.request('GET','/ranking/me/match'))['currentMatch']);
      if(idOf(current)!=idOf(match)||current['status']!='scheduled')throw const ApiFailure('This match is no longer available for reporting.');
      if(!mounted)return;
      final payload=await showDialog<Json>(context:context,builder:(_)=>ResultDialog(match:current));
      if(payload==null||!mounted)return;
      await widget.session.request('POST','/ranking/matches/result',body:payload);
      if(mounted)tell(context,'Result submitted to the server.');
      await refresh();
    }catch(e){if(mounted)tell(context,safeError(e));await refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> unregister(Future<void> Function() refresh)async {
    if(busy)return;
    if(!await confirmAction(context,'Leave the ranking?','Your ranking registration and future participation will be affected.',action:'Leave ranking'))return;
    if(!mounted||busy)return;
    setState(()=>busy=true);
    try{await widget.session.request('POST','/ranking/unregister');await widget.session.reloadUser();await refresh();}
    catch(e){if(mounted)tell(context,safeError(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> link(MtcLink link)async{try{await openMtcLink(link);}catch(e){if(mounted)tell(context,safeError(e));}}
  @override
  Widget build(BuildContext context)=>Column(children:[
    SingleChildScrollView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.symmetric(horizontal:18,vertical:8),child:Wrap(spacing:8,children:[
      for(final entry in ['My match','Standings','Round matches','Players'].asMap().entries)
        ChoiceChip(label:Text(entry.value),selected:tab==entry.key,onSelected:busy?null:(_)=>setState(()=>tab=entry.key)),
    ])),
    Expanded(child:AsyncPage<Json>(key:ValueKey(tab),load:load,builder:(ctx,data,refresh)=>RefreshIndicator(onRefresh:refresh,
      child:ListView(padding:const EdgeInsets.all(18),physics:const AlwaysScrollableScrollPhysics(),children:[
        if(tab==0) ...myMatch(data,refresh),
        if(tab==1)...[
          SectionTitle('Standings',subtitle:string(object(data['season'])['name'],'No active season')),
          const SizedBox(height:12),
          if(objects(data['standings']).isEmpty)const EmptyState('Standings are not available yet.'),
          ...objects(data['standings']).map((row)=>Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(padding:8,child:ListTile(
            leading:CircleAvatar(backgroundColor:ballLime,foregroundColor:courtGreen,child:Text('${row['rank']??'—'}')),
            title:Text(person(row['player']),style:const TextStyle(fontWeight:FontWeight.w700)),
            subtitle:Text('${row['played']??0} played · ${row['won']??0} won · ${row['lost']??0} lost'),
            trailing:idOf(row['player'])==widget.session.uid?const Text('You',style:TextStyle(color:rallyGreen)):null,
          )))),
        ],
        if(tab==2)...[
          SectionTitle('Published matches',subtitle:'Round ${data['selectedRound']??'—'}'),
          const SizedBox(height:12),
          if(objects(data['matches']).isEmpty)const EmptyState('No published matches in this round.'),
          ...objects(data['matches']).map((m)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            StatusPill(string(m['status'],'Unknown')),const SizedBox(height:8),
            Text('${person(m['playerA'])}  vs  ${person(m['playerB'])}',style:const TextStyle(fontWeight:FontWeight.bold)),
            Text(scoreText(m,'A')),
          ])))),
        ],
        if(tab==3)...[
          const SectionTitle('Registered players'),const SizedBox(height:12),
          if(objects(data['players']).isEmpty)const EmptyState('No registered players to show.'),
          ...objects(data['players']).map((p)=>Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(child:Text(person(p))))),
        ],
      ])))),
  ]);
  List<Widget> myMatch(Json data,Future<void> Function() refresh){
    final season=object(data['season']),upcoming=object(data['upcoming']),my=object(data['myRanking']),match=object(data['currentMatch']);
    final ranked=flag(widget.session.user?['isRanked']);
    return [
      CourtArt(height:164,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.end,children:[
        const Text('SINGLES RANKING',style:TextStyle(color:ballLime,fontWeight:FontWeight.w800,letterSpacing:1.5)),
        const SizedBox(height:8),Text(string(season['name'],string(upcoming['name'],'Find your level')),
          style:const TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w900)),
        const SizedBox(height:8),Text(my['rank']!=null?'Your position #${my['rank']}':season.isEmpty?'No active season':'Round ${data['currentRound']??'—'}',style:const TextStyle(color:Colors.white70)),
      ])),
      const SizedBox(height:14),
      if(upcoming.isNotEmpty)...[
        Panel(child:Text('Upcoming: ${string(upcoming['name'])} · starts ${dateOnly(upcoming['startDate'])}')),
        const SizedBox(height:12),
      ],
      if(match.isEmpty)const EmptyState('You have no published ranking match.'),
      if(match.isNotEmpty)Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        StatusPill(string(match['status'],'Unknown')),const SizedBox(height:10),
        const Text('Your opponent',style:TextStyle(color:Colors.black54)),
        Text(person(match['opponent']),style:const TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:courtGreen)),
        if(string(object(match['opponent'])['phone']).isNotEmpty)SelectableText('Contact: ${string(object(match['opponent'])['phone'])}'),
        const SizedBox(height:10),Text(scoreText(match,string(match['mySide'],'A'))),
        if(match['status']=='scheduled')...[
          const SizedBox(height:12),FilledButton(onPressed:busy?null:()=>report(match,refresh),child:const Text('Report result')),
        ],
      ])),
      const SizedBox(height:14),
      OutlinedButton.icon(onPressed:()=>link(MtcLink.rankingRules),icon:const Icon(Icons.description_outlined),label:const Text('Read ranking rules')),
      OutlinedButton(onPressed:busy?null:()=>link(MtcLink.ranking),child:Text(ranked?'Manage registration on MTC':'Register for ranking on MTC')),
      if(ranked)TextButton(onPressed:busy?null:()=>unregister(refresh),child:const Text('Leave ranking')),
      if(objects(data['history']).isNotEmpty)...[
        const SizedBox(height:16),const SectionTitle('Previous rounds'),const SizedBox(height:8),
        ...objects(data['history']).map((m)=>Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Expanded(child:Text('Round ${m['round']} · ${person(m['opponent'])}')),StatusPill(string(m['result'],string(m['status'])))]),
          Text(scoreText(m,string(m['mySide'],'A'))),
        ])))),
      ],
    ];
  }
}
String scoreText(Json match,String side){
  final a=side=='A';
  final sets=objects(match['sets']).map((s)=>'${s[a?'gamesA':'gamesB']??'—'}–${s[a?'gamesB':'gamesA']??'—'}').join('   ');
  final tb=object(match['superTieBreak']);
  return sets.isEmpty?'No result yet':flag(tb['played'])?'$sets   [${tb[a?'pointsA':'pointsB']}–${tb[a?'pointsB':'pointsA']}]':sets;
}

class ResultDialog extends StatefulWidget{
  const ResultDialog({super.key,required this.match});
  final Json match;
  @override
  State<ResultDialog> createState()=>_ResultDialogState();
}
class _ResultDialogState extends State<ResultDialog>{
  final fields=List.generate(6,(_)=>TextEditingController());
  bool checked=false;
  @override
  void dispose(){for(final f in fields){f.dispose();}super.dispose();}
  List<int?> get values=>fields.map((f)=>int.tryParse(f.text)).toList();
  bool get tied{
    final v=values;
    return v.take(4).every((n)=>n!=null)&&validSet(v[0]!,v[1]!)&&validSet(v[2]!,v[3]!)&&((v[0]!>v[1]!)!=(v[2]!>v[3]!));
  }
  Json? get payload{
    final v=values;
    if(v.take(tied?6:4).any((n)=>n==null))return null;
    try{return rankingResult(idOf(widget.match),string(widget.match['mySide']),v.take(4).cast<int>().toList(),tied?v.skip(4).cast<int>().toList():null);}
    on FormatException{return null;}
  }
  Widget field(int i,String label)=>Expanded(child:TextField(controller:fields[i],keyboardType:TextInputType.number,
    inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(i<4?1:2)],
    decoration:InputDecoration(labelText:label),onChanged:(_)=>setState(()=>checked=false)));
  @override
  Widget build(BuildContext context)=>AlertDialog(title:const Text('Report match result'),
    content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Enter both completed sets. If tied 1–1, enter the match tie-break. Follow the published rules for time-limited matches.'),
      const SizedBox(height:12),const Text('You'),Row(children:[field(0,'Set 1'),const SizedBox(width:8),field(2,'Set 2')]),
      const SizedBox(height:12),Text(person(widget.match['opponent'])),Row(children:[field(1,'Set 1'),const SizedBox(width:8),field(3,'Set 2')]),
      if(tied)...[const SizedBox(height:12),const Text('Match tie-break'),Row(children:[field(4,'You'),const SizedBox(width:8),field(5,'Opponent')])],
      if(payload==null)const Padding(padding:EdgeInsets.only(top:8),child:Text('Valid sets: 6–0 to 6–4, 7–5, 7–6. Tie-break: first to 10, by two.')),
      CheckboxListTile(contentPadding:EdgeInsets.zero,value:checked,onChanged:payload==null?null:(v)=>setState(()=>checked=v==true),
        title:const Text('I confirm this result is correct.')),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
      FilledButton(onPressed:checked&&payload!=null?()=>Navigator.pop(context,payload):null,child:const Text('Submit'))]);
}
