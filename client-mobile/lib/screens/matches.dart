import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../widgets/design.dart';
import 'admin.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key,required this.session});
  final Session session;
  @override
  State<MatchesScreen> createState()=>_MatchesScreenState();
}
class _MatchesScreenState extends State<MatchesScreen> {
  String filter='upcoming';
  Future<List<MatchInfo>> load() async {
    final path=filter=='history'||filter=='vote'?'/match/view-all':'/match/view-open-match';
    return objects(await widget.session.request('GET',path)).map(MatchInfo.new).toList();
  }
  @override
  Widget build(BuildContext context)=>Column(children:[
    Padding(padding:const EdgeInsets.fromLTRB(18,8,18,8),child:SizedBox(width:double.infinity,
      child:SegmentedButton<String>(showSelectedIcon:false,segments:const [
        ButtonSegment(value:'upcoming',label:Text('Upcoming')),
        ButtonSegment(value:'mine',label:Text('Mine')),
        ButtonSegment(value:'history',label:Text('History')),
        ButtonSegment(value:'vote',label:Text('Vote')),
      ],selected:{filter},onSelectionChanged:(v)=>setState(()=>filter=v.first)))),
    Expanded(child:AsyncPage<List<MatchInfo>>(key:ValueKey(filter),load:load,builder:(ctx,matches,refresh){
      final uid=widget.session.uid;
      final visible=matches.where((m)=>switch(filter){
        'mine'=>m.isMine(uid),
        'history'=>m.isMine(uid)&&{'Played','Closed','Cancelled'}.contains(m.status),
        'vote'=>voteCandidates(m,uid).isNotEmpty,
        _=>{'Open','Full','Ready','Playing'}.contains(m.status),
      }).toList()
        ..sort((a,b)=>filter=='history'?string(b.raw['date']).compareTo(string(a.raw['date'])):string(a.raw['date']).compareTo(string(b.raw['date'])));
      return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.fromLTRB(18,10,18,24),
        physics:const AlwaysScrollableScrollPhysics(),children:[
          if(filter=='upcoming') ...[
            CourtArt(height:156,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.end,children:[
              const Text('LET’S PLAY',style:TextStyle(color:ballLime,fontWeight:FontWeight.w800,letterSpacing:2)),
              const SizedBox(height:8),Text('See you on court.',style:Theme.of(ctx).textTheme.headlineSmall?.copyWith(color:Colors.white,fontWeight:FontWeight.w900)),
              const SizedBox(height:5),Text('${visible.length} upcoming matches',style:const TextStyle(color:Colors.white70)),
            ])),const SizedBox(height:20),
          ],
          SectionTitle(filter=='vote'?'Matches open for voting':filter=='history'?'Match history':filter=='mine'?'Your matches':'Find a game'),
          const SizedBox(height:12),
          if(visible.isEmpty)EmptyState(filter=='vote'?'No played matches to vote on right now.':'No matches to display right now.'),
          ...visible.map((m)=>Padding(padding:const EdgeInsets.only(bottom:12),child:MatchCard(match:m,uid:uid,onTap:()async{
            if(!validId(m.id))return;
            await Navigator.push(ctx,MaterialPageRoute<void>(builder:(_)=>MatchDetail(session:widget.session,matchId:m.id)));
            await refresh();
          }))),
        ]));
    })),
  ]);
}

class MatchCard extends StatelessWidget {
  const MatchCard({super.key,required this.match,required this.uid,required this.onTap});
  final MatchInfo match;
  final String uid;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context)=>Appear(child:Panel(child:InkWell(
    borderRadius:BorderRadius.circular(14),onTap:onTap,child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[StatusPill(match.status),const Spacer(),const Icon(Icons.chevron_right,color:rallyGreen)]),
      const SizedBox(height:12),
      Text(match.venue,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w800,color:courtGreen)),
      const SizedBox(height:8),Row(children:[const Icon(Icons.calendar_today_outlined,size:16,color:rallyGreen),const SizedBox(width:7),
        Expanded(child:Text('${match.date} · ${match.time}',style:const TextStyle(fontWeight:FontWeight.w500)))]),
      const SizedBox(height:14),
      Row(children:[Text('${match.players.length}/${match.capacity} players',style:const TextStyle(fontWeight:FontWeight.w700)),
        const Spacer(),Text('${money(match.price)} / player',style:const TextStyle(color:courtGreen,fontWeight:FontWeight.w800))]),
      const SizedBox(height:8),
      TweenAnimationBuilder<double>(tween:Tween(begin:0,end:match.occupancy),duration:motion(context,550),builder:(context,v,child)=>ClipRRect(
        borderRadius:BorderRadius.circular(20),child:LinearProgressIndicator(value:v,minHeight:7,backgroundColor:const Color(0xFFE7EDE4),color:rallyGreen))),
      const SizedBox(height:8),
      Text(match.status=='Played'&&voteCandidates(match,uid).isNotEmpty?'Voting open':match.status=='Closed'?'Match finished':match.isPlayer(uid)?'You’re playing':match.isBackup(uid)?'You’re a backup':
        match.status=='Full'?'${match.backups.length}/${match.backupCapacity} backup spots taken':'${match.spots} spots available',
        style:TextStyle(color:match.isMine(uid)?rallyGreen:Colors.black54,fontWeight:match.isMine(uid)?FontWeight.w700:FontWeight.normal)),
    ]))));
}

class MatchDetail extends StatefulWidget {
  const MatchDetail({super.key,required this.session,required this.matchId});
  final Session session;
  final String matchId;
  @override
  State<MatchDetail> createState()=>_MatchDetailState();
}
class _MatchDetailState extends State<MatchDetail> {
  bool busy=false;
  Future<MatchInfo> load()async=>MatchInfo(object(await widget.session.request('GET','/match/view-match/${mongoId(widget.matchId)}')));
  Future<void> join(MatchInfo m,bool backup,Future<void> Function() refresh)async{
    if(busy)return;
    setState(()=>busy=true);
    try{
      // Fetch live account and match data before presenting any payment choice.
      await widget.session.reloadUser();
      final latest=await load();
      final u=widget.session.user;
      final suspended=DateTime.tryParse(string(u?['suspendedUntil']));
      if(!widget.session.verified || widget.session.termsRequired ||
        (suspended!=null&&suspended.isAfter(DateTime.now())) ||
        (backup?!latest.canBackup(widget.session.uid):!latest.canJoin(widget.session.uid))){
        throw const ApiFailure('This match is not available for your account.');
      }
      if(!mounted)return;
      final method=await showModalBottomSheet<String>(context:context,isScrollControlled:true,useSafeArea:true,builder:(ctx)=>PaymentSheet(
        match:latest,backup:backup,balance:number(u?['walletBalance'])));
      if(method==null || !mounted)return;
      if(latest.price==null)throw const ApiFailure('Price unavailable. Please refresh.');
      await widget.session.request('POST','/match/join/${mongoId(m.id)}',body:{'asBackup':backup,'paymentMethod':method});
      if(mounted)tell(context,'You joined the match. Check your updated registration below.');
      await refresh();
      await widget.session.reloadUser();
    }catch(e){if(mounted)tell(context,safeError(e));await refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> leave(MatchInfo m,Future<void> Function() refresh)async{
    if(busy)return;
    if(!await confirmAction(context,'Leave this match?','Your place may be taken by another player. The server will check the cancellation deadline and any refund.',action:'Leave match'))return;
    if(!mounted||busy)return;
    setState(()=>busy=true);
    try{
      await widget.session.request('POST','/match/leave/${mongoId(m.id)}');
      if(mounted)tell(context,'You left the match.');
      await refresh();
      await widget.session.reloadUser();
    }catch(e){if(mounted)tell(context,safeError(e));await refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Match details')),
    body:AsyncPage<MatchInfo>(load:load,builder:(ctx,m,refresh){
      final uid=widget.session.uid;
      final eligible=widget.session.verified && !widget.session.termsRequired;
      final suspended=DateTime.tryParse(string(widget.session.user?['suspendedUntil']));
      final isSuspended=suspended!=null&&suspended.isAfter(DateTime.now());
      return RefreshIndicator(onRefresh:refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(18),children:[
        Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          StatusPill(m.status),const SizedBox(height:12),SectionTitle(m.venue,subtitle:'${m.date} · ${m.time}'),
          if(m.address.isNotEmpty)Padding(padding:const EdgeInsets.only(top:10),child:Text(m.address)),
          const SizedBox(height:15),Text('${money(m.price)} per player',style:const TextStyle(fontSize:24,fontWeight:FontWeight.w800,color:courtGreen)),
          const SizedBox(height:10),Wrap(spacing:6,runSpacing:6,children:m.courts.map((c)=>Chip(label:Text('Court ${c['courtNumber'] ?? '—'} · ${string(c['surface'],'Surface')}'))).toList()),
        ])),
        const SizedBox(height:16),
        if(canManageMatch(widget.session,m)) ...[
          OutlinedButton.icon(onPressed:busy?null:()async{
            await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>AdminMatchDetail(session:widget.session,matchId:m.id)));
            await refresh();
          },icon:const Icon(Icons.admin_panel_settings_outlined),label:const Text('Manage match')),
          const SizedBox(height:10),
        ],
        if(m.isMine(uid)) ...[
          Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(m.isPlayer(uid)?'You are registered':'You are on the backup list',style:const TextStyle(fontWeight:FontWeight.w800,color:rallyGreen)),
            const SizedBox(height:6),
            ...[...m.players,...m.backups].where((p)=>idOf(p['user'])==uid).map((p){
              final payment=object(p['payment']);
              return Text('Payment: ${string(payment['method'],'—')} · ${human(string(payment['status'],'—'))}');
            }),
            if({'Open','Full','Ready'}.contains(m.status)) ...[
              const SizedBox(height:12),OutlinedButton(onPressed:busy?null:()=>leave(m,refresh),child:const Text('Leave match')),
              const Text('Player cancellations less than 24h before start are restricted.',style:TextStyle(color:Colors.black54,fontSize:12)),
            ],
          ])),const SizedBox(height:14),
        ] else if(m.canJoin(uid)||m.canBackup(uid)) ...[
          FilledButton.icon(onPressed:busy||!eligible||isSuspended?null:()=>join(m,m.canBackup(uid),refresh),icon:const Icon(Icons.sports_tennis),
            label:Text(busy?'Please wait…':m.canBackup(uid)?'Join as backup':'Join match')),
          if(!eligible)const Text('Verify your account and accept the current terms to join.'),
          if(isSuspended)const Text('Your account is currently suspended.'),
          const SizedBox(height:15),
        ],
        SectionTitle('Players',subtitle:'${m.players.length} of ${m.capacity} spots taken'),
        const SizedBox(height:10),Panel(child:playerList(m.players,uid)),
        const SizedBox(height:18),SectionTitle('Backups',subtitle:'${m.backups.length} of ${m.backupCapacity} spots taken'),
        const SizedBox(height:10),Panel(child:playerList(m.backups,uid)),
        if(voteCandidates(m,uid).isNotEmpty)...[
          const SizedBox(height:18),const SectionTitle('Vote on tennis levels'),const SizedBox(height:8),
          VotePanel(session:widget.session,match:m),
        ],
        if(objects(m.raw['generatedMatches']).isNotEmpty)...[
          const SizedBox(height:18),const SectionTitle('Court assignments'),const SizedBox(height:10),
          ...objects(m.raw['generatedMatches']).map((game)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Round ${game['round']??'—'} · Court ${game['court']??'—'}',style:const TextStyle(fontWeight:FontWeight.bold)),
            const SizedBox(height:6),
            Text('${person(object(game['teamA'])['player1'])} & ${person(object(game['teamA'])['player2'])}'),
            const Text('vs',style:TextStyle(color:Colors.black54)),
            Text('${person(object(game['teamB'])['player1'])} & ${person(object(game['teamB'])['player2'])}'),
            if(flag(game['hasBye']))Text('Bye: ${person(game['byePlayer'])}'),
          ])))),
        ],
      ]));
    }));
  Widget playerList(List<Json> players,String uid)=>players.isEmpty?const Text('No players yet.'):
    Column(children:players.map((p){
      final name=person(p['user']);
      return ListTile(contentPadding:EdgeInsets.zero,leading:CircleAvatar(backgroundColor:ballLime,foregroundColor:courtGreen,
        child:Text(name.isNotEmpty?name.characters.first.toUpperCase():'?')),title:Text(name),
        subtitle:Text('NTRP ${number(object(p['user'])['ntrplvl'])??'—'}'),
        trailing:idOf(p['user'])==uid?const Text('You',style:TextStyle(color:rallyGreen,fontWeight:FontWeight.w700)):null);
    }).toList());
}

class PaymentSheet extends StatefulWidget {
  const PaymentSheet({super.key,required this.match,required this.backup,required this.balance});
  final MatchInfo match;
  final bool backup;
  final num? balance;
  @override
  State<PaymentSheet> createState()=>_PaymentSheetState();
}
class _PaymentSheetState extends State<PaymentSheet> {
  String? method;
  @override
  Widget build(BuildContext context)=>SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(22),child:Column(
    crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      SectionTitle(widget.backup?'Join as backup':'Choose payment method',subtitle:'Estimated amount: ${money(widget.match.price)} per player'),
      if(widget.backup)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('No transfer is required now. Wallet funds are held; if a spot opens, the server may promote you automatically.')),
      ...widget.match.methods.map((p){
        final type=string(p['type']);
        final disabled=type=='wallet'&&(widget.match.price==null||widget.balance==null||widget.balance!<widget.match.price!);
        return Padding(padding:const EdgeInsets.only(top:8),child:Panel(padding:4,child:ListTile(
          enabled:!disabled,onTap:disabled?null:()=>setState(()=>method=type),
          leading:Icon(method==type?Icons.radio_button_checked:Icons.radio_button_off,color:rallyGreen),
          title:Text(type.toUpperCase()),subtitle:Text(type=='wallet'?(disabled?'Insufficient balance':'${money(widget.balance)} available'):
            widget.backup?'Pay only if promoted':string(p['value'],'Payment instructions from organiser')),
        )));
      }),
      if(widget.match.methods.isEmpty)const EmptyState('No payment methods are available.'),
      const SizedBox(height:16),FilledButton(onPressed:method==null?null:()=>Navigator.pop(context,method),child:Text(widget.backup?'Confirm backup':'Confirm registration')),
    ])));
}

class VotePanel extends StatefulWidget {
  const VotePanel({super.key,required this.session,required this.match});
  final Session session;
  final MatchInfo match;
  @override
  State<VotePanel> createState()=>_VotePanelState();
}
class _VotePanelState extends State<VotePanel>{
  bool busy=false;
  Future<Set<String>> load()async{
    final result=object(await widget.session.request('GET','/vote/match/${mongoId(widget.match.id)}'));
    final ids=result['votedUserIds'];
    return ids is List<Object?>?ids.whereType<String>().toSet():<String>{};
  }
  List<Json> get candidates => voteCandidates(widget.match,widget.session.uid);
  Future<void> vote(Json p,int value,Future<void> Function() refresh)async{
    if(busy)return;
    final approved=await confirmAction(context,'Confirm vote','Submit your honest assessment for ${person(p)}? Votes cannot be edited.');
    if(!approved||!mounted||busy)return;
    setState(()=>busy=true);
    try{
      await widget.session.request('POST','/vote/match/${mongoId(widget.match.id)}',body:{'votedUserId':mongoId(idOf(p)),'value':value});
      await refresh();
    }catch(e){if(mounted)tell(context,safeError(e));await refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Panel(child:AsyncPage<Set<String>>(load:load,builder:(ctx,voted,refresh)=>Column(
    crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Vote on each player’s recorded NTRP level: Lower if their ability is below it, Accurate if it matches, or Higher if their ability is above it. Votes are final.'),
      if(candidates.isEmpty)const Text('No players to vote for.'),
      ...candidates.map((p)=>Padding(padding:const EdgeInsets.only(top:12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(person(p)+' · NTRP '+(number(p['ntrplvl'])?.toStringAsFixed(1)??'—'),style:const TextStyle(fontWeight:FontWeight.w700)),
        if(voted.contains(idOf(p)))const Text('Voted',style:TextStyle(color:rallyGreen))
        else Wrap(spacing:6,children:[
          for(final v in [-1,0,1]) OutlinedButton(onPressed:busy?null:()=>vote(p,v,refresh),child:Text(v==-1?'Lower':v==0?'Accurate':'Higher')),
        ]),
      ]))),
    ])));
}
