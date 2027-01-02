import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../widgets/design.dart';

bool isAdmin(Session s)=>s.user?['role']=='admin';
bool canManageMatches(Session s)=>s.signedIn&&{'admin','booker'}.contains(s.user?['role']);
bool canManageMatch(Session s,MatchInfo m)=>canManageMatches(s)&&
    (isAdmin(s)||idOf(m.raw['createdBy'])==s.uid);
String locationSlug(Json location){
  final slug=string(location['slug']);
  if(!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(slug))throw const FormatException('Invalid location.');
  return slug;
}

Future<List<Json>> locations(Session s)async=>objects(await s.request('GET','/location/view-all'));
const courtSurfaces=['Quick','Hard','Clay','Grass'];
const externalMethods=['cash','bizum','revolut','paypal'];

Future<void> openPage(BuildContext context,Widget screen,Future<void> Function() refresh)async{
  await Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>screen));
  await refresh();
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key,required this.session});
  final Session session;
  @override
  State<AdminScreen> createState()=>_AdminScreenState();
}
class _AdminScreenState extends State<AdminScreen>{
  String section='matches';
  String search='';
  bool includeFinished=false;
  Session get session=>widget.session;
  Future<List<Json>> load()async{
    if(section=='courts')return locations(session);
    if(section=='players')return objects(await session.request('GET','/user/all-users'));
    return objects(await session.request('GET','/match/view-all'));
  }
  @override
  Widget build(BuildContext context){
    if(!canManageMatches(session))return const EmptyState('Administration is restricted to authorised staff.');
    return Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(18,10,18,8),child:SizedBox(width:double.infinity,
        child:SegmentedButton<String>(showSelectedIcon:false,
          segments:[
            const ButtonSegment(value:'matches',label:Text('Matches')),
            const ButtonSegment(value:'courts',label:Text('Courts')),
            if(isAdmin(session))const ButtonSegment(value:'players',label:Text('Players')),
          ],selected:{section},onSelectionChanged:(v)=>setState((){section=v.first;search='';})))),
      Expanded(child:AsyncPage<List<Json>>(key:ValueKey(section),load:load,builder:(ctx,data,refresh){
        if(section=='courts')return venueList(ctx,data,refresh);
        if(section=='players')return playerList(ctx,data,refresh);
        final matches=data.map(MatchInfo.new).where((m)=>canManageMatch(session,m)&&
          (includeFinished||!{'Closed','Cancelled'}.contains(m.status))).toList()
          ..sort((a,b)=>string(b.raw['date']).compareTo(string(a.raw['date'])));
        return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(18),
          physics:const AlwaysScrollableScrollPhysics(),children:[
            CourtArt(height:142,child:Column(mainAxisAlignment:MainAxisAlignment.end,crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Icon(Icons.admin_panel_settings_outlined,color:ballLime,size:30),
              const SizedBox(height:8),Text('Match management',style:Theme.of(ctx).textTheme.headlineSmall?.copyWith(color:Colors.white,fontWeight:FontWeight.w900)),
              Text(matches.length.toString()+' matches',style:const TextStyle(color:Colors.white70)),
            ])),
            const SizedBox(height:16),
            FilledButton.icon(onPressed:session.verified?()=>openPage(ctx,CreateMatchScreen(session:session),refresh):null,
              icon:const Icon(Icons.add),label:const Text('Create match')),
            if(!session.verified)const Padding(padding:EdgeInsets.only(top:8),child:Text('Verify your account before creating a match.')),
            SwitchListTile(contentPadding:EdgeInsets.zero,value:includeFinished,
              title:const Text('Include closed and cancelled matches'),onChanged:(v)=>setState(()=>includeFinished=v)),
            if(matches.isEmpty)const EmptyState('No matches available.'),
            for(final m in matches)Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(padding:6,
              child:ListTile(
                title:Text(m.venue,style:const TextStyle(fontWeight:FontWeight.w800,color:courtGreen)),
                subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text(m.date+' · '+m.time),
                  Text(m.players.length.toString()+'/'+m.capacity.toString()+' players · '+money(m.price)+' each'),
                  const SizedBox(height:5),StatusPill(m.status),
                ]),
                trailing:const Icon(Icons.chevron_right),
                onTap:validId(m.id)?()=>openPage(ctx,AdminMatchDetail(session:session,matchId:m.id),refresh):null,
              ))),
          ]));
      })),
    ]);
  }
  Widget venueList(BuildContext ctx,List<Json> data,Future<void> Function() refresh){
    final list=[...data]..sort((a,b)=>string(a['name']).compareTo(string(b['name'])));
    return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(18),
      physics:const AlwaysScrollableScrollPhysics(),children:[
        const SectionTitle('Locations & courts',subtitle:'Manage venues, numbered courts and playing surfaces.'),
        const SizedBox(height:12),
        if(isAdmin(session))FilledButton.icon(onPressed:()=>openPage(ctx,CreateLocationScreen(session:session),refresh),
          icon:const Icon(Icons.add_location_alt_outlined),label:const Text('Create location')),
        const SizedBox(height:12),
        if(list.isEmpty)const EmptyState('No locations yet.'),
        for(final v in list)Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(padding:6,
          child:ListTile(
            leading:const CircleAvatar(backgroundColor:ballLime,foregroundColor:courtGreen,child:Icon(Icons.sports_tennis)),
            title:Text(string(v['name'],'Location'),style:const TextStyle(fontWeight:FontWeight.w800)),
            subtitle:Text(objects(v['courts']).length.toString()+' courts · '+(flag(v['active'])?'Active':'Inactive')),
            trailing:const Icon(Icons.chevron_right),
            onTap:()=>openPage(ctx,LocationDetail(session:session,slug:locationSlug(v)),refresh),
          ))),
      ]));
  }
  Widget playerList(BuildContext ctx,List<Json> data,Future<void> Function() refresh){
    final list=data.where((p)=>person(p).toLowerCase().contains(search.toLowerCase())).toList()
      ..sort((a,b)=>person(a).compareTo(person(b)));
    return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(18),
      physics:const AlwaysScrollableScrollPhysics(),children:[
        const SectionTitle('Players',subtitle:'Find players and update their account status or level.'),
        const SizedBox(height:10),
        TextField(decoration:const InputDecoration(labelText:'Search players',prefixIcon:Icon(Icons.search)),
          onChanged:(v)=>setState(()=>search=v)),
        const SizedBox(height:10),
        if(list.isEmpty)const EmptyState('No matching players.'),
        for(final p in list)Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(padding:4,child:ListTile(
          title:Text(person(p)),subtitle:Text('NTRP '+(number(p['ntrplvl'])?.toStringAsFixed(1)??'—')+
            ' · '+string(p['role'],'user')),
          trailing:StatusPill(flag(p['isActive'])?'Active':'Inactive'),
          onTap:validId(idOf(p))?()=>openPage(ctx,AdminPlayerDetail(session:session,playerId:idOf(p)),refresh):null,
        ))),
      ]));
  }
}

class CreateLocationScreen extends StatefulWidget{
  const CreateLocationScreen({super.key,required this.session});
  final Session session;
  @override
  State<CreateLocationScreen> createState()=>_CreateLocationScreenState();
}
class _CreateLocationScreenState extends State<CreateLocationScreen>{
  final form=GlobalKey<FormState>();
  final name=TextEditingController(),address=TextEditingController(),count=TextEditingController(text:'1');
  bool busy=false;
  @override
  void dispose(){name.dispose();address.dispose();count.dispose();super.dispose();}
  Future<void> save()async{
    if(busy||!isAdmin(widget.session)||!form.currentState!.validate())return;
    setState(()=>busy=true);
    try{
      await widget.session.request('POST','/location/new',body:{
        'name':name.text.trim(),'address':address.text.trim(),'courts':int.parse(count.text.trim()),
      });
      if(mounted)Navigator.pop(context,true);
    }catch(e){if(mounted)tell(context,safeError(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>PopScope(canPop:!busy,child:Scaffold(
    appBar:AppBar(title:const Text('New location')),
    body:ListView(padding:const EdgeInsets.all(22),children:[
      const SectionTitle('Create a venue',subtitle:'Numbered courts are created automatically. You can set surfaces afterwards.'),
      const SizedBox(height:18),
      Form(key:form,child:Column(children:[
        TextFormField(controller:name,enabled:!busy,maxLength:50,decoration:const InputDecoration(labelText:'Location name'),
          validator:(s)=>((s??'').trim().length>=5&&(s??'').trim().length<=50)?null:'Enter 5–50 characters.'),
        const SizedBox(height:10),
        TextFormField(controller:address,enabled:!busy,maxLength:2000,maxLines:2,
          decoration:const InputDecoration(labelText:'Address'),validator:(s)=>(s??'').trim().length>=5?null:'Enter an address.'),
        const SizedBox(height:10),
        TextFormField(controller:count,enabled:!busy,keyboardType:TextInputType.number,
          decoration:const InputDecoration(labelText:'Number of courts'),
          validator:(s){final n=int.tryParse(s??'');return n!=null&&n>=1&&n<=100?null:'Enter 1–100.';}),
      ])),
      const SizedBox(height:20),FilledButton(onPressed:busy?null:save,child:Text(busy?'Saving…':'Create location')),
    ]),
  ));
}

class LocationDetail extends StatefulWidget{
  const LocationDetail({super.key,required this.session,required this.slug});
  final Session session;
  final String slug;
  @override
  State<LocationDetail> createState()=>_LocationDetailState();
}
class _LocationDetailState extends State<LocationDetail>{
  bool busy=false;
  Future<Json> load()async{
    for(final v in await locations(widget.session)){if(v['slug']==widget.slug)return v;}
    throw const ApiFailure('Location no longer available.');
  }
  Future<void> change(String method,String path,Future<void> Function() refresh,{Json? body})async{
    if(busy||!isAdmin(widget.session))return;
    setState(()=>busy=true);
    try{await widget.session.request(method,path,body:body);await refresh();}
    catch(e){if(mounted)tell(context,safeError(e));await refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> add(Json v,Future<void> Function() refresh)async{
    if(busy||!isAdmin(widget.session))return;
    final result=await showDialog<Json>(context:context,builder:(_)=>const CourtDialog());
    if(result==null||!mounted)return;
    await change('POST','/location/'+locationSlug(v)+'/courts',refresh,body:result);
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Location details')),
    body:AsyncPage<Json>(load:load,builder:(ctx,v,refresh){
      final slug=locationSlug(v),active=flag(v['active']),admin=isAdmin(widget.session);
      final courts=objects(v['courts']).toList()..sort((a,b)=>(number(a['number'])??0).compareTo(number(b['number'])??0));
      return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(18),physics:const AlwaysScrollableScrollPhysics(),children:[
        Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          SectionTitle(string(v['name'],'Location'),subtitle:string(v['address'])),
          const SizedBox(height:8),StatusPill(active?'Active':'Inactive'),
          if(admin) ...[
            SwitchListTile(contentPadding:EdgeInsets.zero,value:active,title:const Text('Location active'),
              onChanged:busy?null:(_)async{
                if(await confirmAction(context,active?'Deactivate venue?':'Activate venue?',
                  active?'This venue will no longer be selectable for new matches. Existing matches remain.':'This venue becomes selectable for new matches.')){
                  if(mounted)await change('POST','/location/status/'+slug,refresh);
                }
              }),
            SwitchListTile(contentPadding:EdgeInsets.zero,value:flag(v['favorite']),title:const Text('Favourite venue'),
              onChanged:busy||!active?null:(_)=>change('POST','/location/favorite/'+slug,refresh)),
          ],
        ])),
        const SizedBox(height:16),SectionTitle('Courts',subtitle:courts.length.toString()+' registered courts'),
        const SizedBox(height:10),
        if(admin)FilledButton.icon(onPressed:busy||!active?null:()=>add(v,refresh),
          icon:const Icon(Icons.add),label:const Text('Add individual court')),
        const SizedBox(height:10),
        for(final court in courts)Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(padding:8,child:Column(children:[
          ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.sports_tennis,color:rallyGreen),
            title:Text('Court '+(number(court['number'])?.toString()??'—')),
            subtitle:Text(string(court['surface'],'Surface not set')),
            trailing:IconButton(tooltip:'Favourite court',icon:Icon(flag(court['favorite'])?Icons.star:Icons.star_border,color:rallyGreen),
              onPressed:admin&&active&&!busy&&number(court['number'])!=null?()=>change('PATCH',
                '/location/'+slug+'/courts/'+number(court['number'])!.toInt().toString()+'/favorite',refresh):null)),
          if(admin&&number(court['number'])!=null)DropdownButtonFormField<String>(
            key:ValueKey('surface-'+string(court['surface'])+'-'+number(court['number']).toString()),
            value:courtSurfaces.contains(court['surface'])?court['surface'] as String:null,
            decoration:const InputDecoration(labelText:'Surface'),isExpanded:true,
            items:courtSurfaces.map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),
            onChanged:busy||!active?null:(s){if(s!=null)change('PUT','/location/'+slug,refresh,
              body:{'courtNumber':number(court['number'])!.toInt(),'surface':s});}),
        ]))),
      ]));
    }));
}

class CourtDialog extends StatefulWidget{
  const CourtDialog({super.key});
  @override
  State<CourtDialog> createState()=>_CourtDialogState();
}
class _CourtDialogState extends State<CourtDialog>{
  final number=TextEditingController();
  final key=GlobalKey<FormState>();
  String surface='Quick';
  @override
  void dispose(){number.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>AlertDialog(title:const Text('Add court'),
    content:Form(key:key,child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextFormField(controller:number,keyboardType:TextInputType.number,
        decoration:const InputDecoration(labelText:'Court number'),
        validator:(s){final n=int.tryParse(s??'');return n!=null&&n>=1&&n<=100?null:'Enter 1–100.';}),
      const SizedBox(height:12),DropdownButtonFormField<String>(value:surface,isExpanded:true,
        decoration:const InputDecoration(labelText:'Surface'),
        items:courtSurfaces.map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),
        onChanged:(s)=>setState(()=>surface=s??surface)),
    ])),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
      FilledButton(onPressed:(){if(key.currentState!.validate())Navigator.pop(context,{'courtNumber':int.parse(number.text),'surface':surface});},
        child:const Text('Add court'))]);
}

class CreateMatchScreen extends StatefulWidget{
  const CreateMatchScreen({super.key,required this.session});
  final Session session;
  @override
  State<CreateMatchScreen> createState()=>_CreateMatchScreenState();
}
class _CreateMatchScreenState extends State<CreateMatchScreen>{
  final form=GlobalKey<FormState>();
  final prices=<int,TextEditingController>{};
  final paymentInfo=<String,TextEditingController>{};
  final selectedCourts=<int>{};
  final methods=<String>{};
  String? slug;
  DateTime? day;
  TimeOfDay start=const TimeOfDay(hour:10,minute:0),end=const TimeOfDay(hour:12,minute:0);
  bool busy=false;
  @override
  void dispose(){for(final c in [...prices.values,...paymentInfo.values]){c.dispose();}super.dispose();}
  double? price(int n)=>double.tryParse((prices[n]?.text??'').trim().replaceAll(',','.'));
  bool validPrice(double? n)=>n!=null&&n.isFinite&&n>=0&&n<=10000;
  String time(TimeOfDay t)=>t.hour.toString().padLeft(2,'0')+':'+t.minute.toString().padLeft(2,'0');
  double get total=>selectedCourts.fold<double>(0,(sum,n)=>sum+(validPrice(price(n))?price(n)!:0));
  Future<void> selectDate()async{
    final now=DateTime.now(),today=DateTime(now.year,now.month,now.day);
    final first=today.add(const Duration(days:1));
    final result=await showDatePicker(context:context,initialDate:day??first,firstDate:first,lastDate:today.add(const Duration(days:30)));
    if(result!=null&&mounted)setState(()=>day=result);
  }
  Future<void> selectTime(bool beginning)async{
    final result=await showTimePicker(context:context,initialTime:beginning?start:end,
      builder:(ctx,child)=>MediaQuery(data:MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat:true),child:child!));
    if(result!=null&&mounted)setState((){if(beginning){start=result;}else{end=result;}});
  }
  Future<void> save()async{
    if(busy||!canManageMatches(widget.session)||!widget.session.verified||!form.currentState!.validate())return;
    if(slug==null||day==null||selectedCourts.isEmpty||methods.isEmpty||time(start).compareTo(time(end))>=0){
      tell(context,'Choose a date, venue, courts, payment method and valid start/end times.');return;
    }
    if(!await confirmAction(context,'Publish match?',
      'You will be automatically registered as the paid organiser. Players may join the published match.',action:'Publish'))return;
    if(!mounted||busy)return;
    setState(()=>busy=true);
    try{
      final sorted=selectedCourts.toList()..sort();
      await widget.session.request('POST','/match/new',body:{
        'locationSlug':slug!,
        'date':dateInput(day!),'startTime':time(start),'endTime':time(end),
        'courts':sorted.map((n)=>{'courtNumber':n,'price':price(n)!}).toList(),
        'paymentMethods':methods.map((method)=>{'type':method,'value':{'cash','wallet'}.contains(method)?'NA':paymentInfo[method]!.text.trim()}).toList(),
      });
      if(mounted)Navigator.pop(context,true);
    }catch(e){if(mounted)tell(context,safeError(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>PopScope(canPop:!busy,child:Scaffold(
    appBar:AppBar(title:const Text('New match')),
    body:AsyncPage<List<Json>>(load:()=>locations(widget.session),builder:(ctx,data,refresh){
      final venues=data.where((v)=>flag(v['active'])).toList();
      final matching=venues.where((v)=>v['slug']==slug);
      final selected=matching.isEmpty?null:matching.first;
      final courts=objects(selected?['courts']).where((v)=>v['active']!=false&&number(v['number'])!=null).toList()
        ..sort((a,b)=>(number(a['number'])??0).compareTo(number(b['number'])??0));
      final sorted=selectedCourts.toList()..sort();
      return ListView(padding:const EdgeInsets.all(18),children:[
        const SectionTitle('Schedule a match',subtitle:'Select courts, a date and how players can pay.'),
        const SizedBox(height:14),
        if(venues.isEmpty)const EmptyState('Create or activate a location first.')
        else Form(key:form,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            DropdownButtonFormField<String>(value:slug,isExpanded:true,decoration:const InputDecoration(labelText:'Location'),
              items:venues.map((v)=>DropdownMenuItem(value:locationSlug(v),child:Text(string(v['name']),overflow:TextOverflow.ellipsis))).toList(),
              onChanged:busy?null:(s)=>setState((){slug=s;selectedCourts.clear();for(final p in prices.values){p.clear();}}),
              validator:(s)=>s==null?'Choose a venue.':null),
            if(selected!=null)...[
              const SizedBox(height:12),const Text('Select courts',style:TextStyle(fontWeight:FontWeight.w700)),
              const SizedBox(height:8),Wrap(spacing:6,runSpacing:6,children:[
                for(final court in courts)FilterChip(
                  label:Text('Court '+number(court['number'])!.toInt().toString()+' · '+string(court['surface'])),
                  selected:selectedCourts.contains(number(court['number'])!.toInt()),
                  onSelected:busy?null:(v)=>setState((){
                    final n=number(court['number'])!.toInt();
                    if(v){selectedCourts.add(n);prices.putIfAbsent(n,TextEditingController.new);}
                    else{selectedCourts.remove(n);}
                  })),
              ]),
              for(final n in sorted)Padding(padding:const EdgeInsets.only(top:10),child:TextFormField(
                key:ValueKey('price-'+n.toString()),controller:prices[n],enabled:!busy,
                keyboardType:const TextInputType.numberWithOptions(decimal:true),
                decoration:InputDecoration(labelText:'Court '+n.toString()+' total price (€)'),
                validator:(_)=>validPrice(price(n))?null:'Enter a valid non-negative price.',
                onChanged:(_)=>setState((){}))),
            ],
          ])),
          const SizedBox(height:12),
          Panel(child:Column(children:[
            ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today),title:const Text('Date'),
              subtitle:Text(day==null?'Choose date':dateInput(day!)),trailing:const Icon(Icons.edit_calendar),onTap:busy?null:selectDate),
            const Divider(),Row(children:[
              Expanded(child:ListTile(contentPadding:EdgeInsets.zero,title:const Text('Start'),subtitle:Text(time(start)),onTap:busy?null:()=>selectTime(true))),
              Expanded(child:ListTile(contentPadding:EdgeInsets.zero,title:const Text('End'),subtitle:Text(time(end)),onTap:busy?null:()=>selectTime(false))),
            ]),
          ])),
          const SizedBox(height:12),
          Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('Payment methods',style:TextStyle(fontWeight:FontWeight.w800,color:courtGreen)),
            for(final method in [...externalMethods,if(flag(widget.session.user?['walletPaymentAllowed']))'wallet']) ...[
              CheckboxListTile(contentPadding:EdgeInsets.zero,title:Text(method.toUpperCase()),value:methods.contains(method),
                onChanged:busy?null:(v)=>setState((){
                  if(v==true){methods.add(method);paymentInfo.putIfAbsent(method,TextEditingController.new);}
                  else{methods.remove(method);}
                })),
              if(methods.contains(method)&&!{'cash','wallet'}.contains(method))
                TextFormField(controller:paymentInfo[method],enabled:!busy,maxLength:200,
                  decoration:InputDecoration(labelText:method.toUpperCase()+' payment instructions',counterText:''),
                  validator:(v)=>(v??'').trim().isEmpty?'Enter payment details.':null),
            ],
          ])),
          const SizedBox(height:14),
          Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text((selectedCourts.length*4).toString()+' player places',style:const TextStyle(fontWeight:FontWeight.w800)),
            Text('Total '+money((total*10).ceil()/10)),
            Text(selectedCourts.isEmpty?'— per player':money((total*10).ceil()/10/(selectedCourts.length*4))+' estimated per player',
              style:const TextStyle(color:courtGreen,fontWeight:FontWeight.w800,fontSize:18)),
          ])),
          const SizedBox(height:16),FilledButton(onPressed:busy?null:save,child:Text(busy?'Publishing…':'Publish match')),
        ])),
      ]);
    }),
  ));
}

class AdminMatchDetail extends StatefulWidget{
  const AdminMatchDetail({super.key,required this.session,required this.matchId});
  final Session session;
  final String matchId;
  @override
  State<AdminMatchDetail> createState()=>_AdminMatchDetailState();
}
class _AdminMatchDetailState extends State<AdminMatchDetail>{
  bool busy=false;
  Session get session=>widget.session;
  String get id=>mongoId(widget.matchId);
  Future<MatchInfo> load()async=>MatchInfo(object(await session.request('GET','/match/view-match/'+id)));
  Future<void> mutate(String method,String path,String title,String description,Future<void> Function() refresh,{Json? body})async{
    if(busy||!canManageMatches(session))return;
    if(!await confirmAction(context,title,description))return;
    if(!mounted||busy)return;
    setState(()=>busy=true);
    try{
      await session.request(method,path,body:body);
      await refresh();
      if(mounted)tell(context,'Updated successfully.');
    }catch(e){if(mounted)tell(context,safeError(e));await refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> addCourts(MatchInfo m,Future<void> Function() refresh)async{
    if(busy)return;
    final used=m.courts.map((c)=>number(c['courtNumber'])?.toInt()).toSet();
    final list=objects(object(m.raw['location'])['courts']).where((c)=>number(c['number'])!=null&&!used.contains(number(c['number'])!.toInt())).toList();
    final result=await showDialog<Json>(context:context,builder:(_)=>AddMatchCourtDialog(courts:list));
    if(result==null||!mounted)return;
    await mutate('POST','/match/add-courts/'+id,'Add court?',
      'Capacity and the estimated price per player will change. Review existing payments separately.',refresh,body:{'courts':[result]});
  }
  Future<void> method(MatchInfo m,Json p,Future<void> Function() refresh)async{
    final current=string(object(p['payment'])['method']);
    final methods=m.methods.map((p)=>string(p['type'])).where((v)=>v!=current&&!(v=='wallet'&&{'Played','Cancelled'}.contains(m.status))).toList();
    final selected=await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(title:const Text('Change payment method'),children:[
      if(methods.isEmpty)const Padding(padding:EdgeInsets.all(16),child:Text('No other payment methods are available.')),
      for(final v in methods)SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,v),child:Text(v.toUpperCase())),
    ]));
    if(selected==null||!mounted)return;
    await mutate('PUT','/admin/payment-method/'+id+'/'+mongoId(idOf(p['user'])),'Change payment method?',
      'The backend may charge or refund the player’s wallet. Confirm the new method: '+selected.toUpperCase()+'.',refresh,body:{'method':selected});
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Manage match')),
    body:AsyncPage<MatchInfo>(load:load,builder:(ctx,m,refresh){
      if(!canManageMatch(session,m))return const EmptyState('You cannot manage this match.');
      final open={'Open','Full'}.contains(m.status),games=objects(m.raw['generatedMatches']);
      final paymentsEditable=!{'Closed'}.contains(m.status);
      final canGenerate=open&&games.isEmpty&&m.players.length>=4&&m.players.length<=m.capacity&&m.players.length%4<=1;
      final canPlay={'Ready','Playing'}.contains(m.status)&&games.isNotEmpty;
      final hasCollected=[...m.players,...m.backups].any((p){
        final payment=object(p['payment']);return payment['method']!='booker'&&
          ({'paid','held'}.contains(payment['status'])||payment['method']=='wallet');
      });
      return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(18),physics:const AlwaysScrollableScrollPhysics(),children:[
        Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          StatusPill(m.status),const SizedBox(height:8),SectionTitle(m.venue,subtitle:m.date+' · '+m.time),
          const SizedBox(height:8),Text(m.players.length.toString()+'/'+m.capacity.toString()+' players · '+money(m.price)+' per player'),
        ])),
        const SizedBox(height:14),const SectionTitle('Match actions'),const SizedBox(height:8),
        if(canGenerate)FilledButton.icon(onPressed:busy?null:()=>mutate('POST','/match/generate/'+id,'Generate pairings?',
          'The server generates two rounds, moves the match to Ready and refunds unused wallet backups.',refresh),
          icon:const Icon(Icons.shuffle),label:const Text('Generate doubles pairings')),
        if(open&&!canGenerate)const Padding(padding:EdgeInsets.symmetric(vertical:6),
          child:Text('Pairings need at least four players, with full groups of four or one bye.')),
        if(canPlay)FilledButton.icon(onPressed:busy?null:()=>mutate('POST','/match/update-status/'+id,'Mark match as played?',
          'Only do this after play has finished. Participants will be able to vote on their court partners.',refresh,body:{'status':'Played'}),
          icon:const Icon(Icons.how_to_vote_outlined),label:const Text('Mark played · Open voting')),
        if(m.status=='Played')...[
          const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('Voting is open. Eligible players can vote in Matches → Vote.')),
          if(isAdmin(session))OutlinedButton(onPressed:busy?null:()=>mutate('POST','/admin/close-match/'+id,'Close voting?',
            'This ends voting and invokes the existing server NTRP settlement. Do not close until voting is complete.',refresh),child:const Text('Close match & voting')),
        ],
        if(open&&!hasCollected)OutlinedButton(onPressed:busy?null:()=>mutate('POST','/match/update-status/'+id,'Cancel match?',
          'This changes the match to Cancelled. The backend does not automatically settle external payments through this action.',refresh,body:{'status':'Cancelled'}),child:const Text('Cancel match')),
        if(open&&hasCollected)const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('Cancellation with collected payments is not offered here; resolve refunds before cancelling.')),
        const SizedBox(height:12),const SectionTitle('Courts'),const SizedBox(height:8),
        Panel(child:Column(children:[
          for(final court in m.courts)ListTile(contentPadding:EdgeInsets.zero,
            title:Text('Court '+(number(court['courtNumber'])?.toString()??'—')+' · '+string(court['surface'])),
            subtitle:Text(money(court['price'])),
            trailing:open&&m.courts.length>1&&m.players.length<=(m.courts.length-1)*4&&number(court['courtNumber'])!=null?
              IconButton(tooltip:'Remove court',onPressed:busy?null:()=>mutate('POST','/match/remove-courts/'+id+'/'+number(court['courtNumber'])!.toInt().toString(),
                'Remove court?','The player capacity and total price will change. Existing payments are not recalculated here.',refresh),icon:const Icon(Icons.remove_circle_outline)):null),
          if(open)OutlinedButton.icon(onPressed:busy?null:()=>addCourts(m,refresh),icon:const Icon(Icons.add),label:const Text('Add court to match')),
        ])),
        const SizedBox(height:14),SectionTitle('Players',subtitle:m.players.length.toString()+' registered'),
        const SizedBox(height:8),
        for(final p in m.players)Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(padding:8,child:Column(children:[
          ListTile(contentPadding:EdgeInsets.zero,title:Text(person(p['user'])),subtitle:Text(
            string(object(p['payment'])['method'],'—')+' · '+string(object(p['payment'])['status'],'—'))),
          if(validId(idOf(p['user'])))Wrap(spacing:8,runSpacing:4,children:[
            if(paymentsEditable&&!{'booker','wallet',''}.contains(string(object(p['payment'])['method'])))
              OutlinedButton(onPressed:busy?null:()=>mutate('PUT','/admin/payment/'+id+'/'+mongoId(idOf(p['user'])),
              'Change payment status?','Confirm the external payment record for '+person(p['user'])+'.',refresh),
                child:Text(object(p['payment'])['status']=='paid'?'Mark unpaid':'Mark paid')),
            if(paymentsEditable&&!{'booker',''}.contains(string(object(p['payment'])['method'])))
              OutlinedButton(onPressed:busy?null:()=>method(m,p,refresh),child:const Text('Change method')),
            if(open&&idOf(p['user'])!=idOf(m.raw['createdBy']))
              TextButton(onPressed:busy?null:()=>mutate('POST','/admin/remove-player/'+id+'/'+mongoId(idOf(p['user'])),
              'Remove player?','The server will handle wallet refunds and backup promotion where applicable.',refresh),child:const Text('Remove')),
          ]),
        ]))),
        const SizedBox(height:14),SectionTitle('Backups',subtitle:m.backups.length.toString()+' waiting'),
        for(final p in m.backups)Panel(padding:6,child:ListTile(title:Text(person(p['user'])),
          subtitle:Text(string(p['status'],'waiting')),
          trailing:open&&validId(idOf(p['user']))?IconButton(tooltip:'Remove backup',
            onPressed:busy?null:()=>mutate('POST','/admin/remove-player/'+id+'/'+mongoId(idOf(p['user'])),
              'Remove backup?','Any eligible held wallet funds are refunded by the server.',refresh),icon:const Icon(Icons.person_remove_outlined)):null)),
        if(games.isNotEmpty)...[
          const SizedBox(height:16),const SectionTitle('Generated pairings'),const SizedBox(height:8),
          for(final g in games)Padding(padding:const EdgeInsets.only(bottom:8),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Round '+(g['round']?.toString()??'—')+' · Court '+(g['court']?.toString()??'—'),style:const TextStyle(fontWeight:FontWeight.w800)),
            Text(person(object(g['teamA'])['player1'])+' & '+person(object(g['teamA'])['player2'])),
            const Text('vs'),Text(person(object(g['teamB'])['player1'])+' & '+person(object(g['teamB'])['player2'])),
          ]))),
        ],
      ]));
    }));
}

class AddMatchCourtDialog extends StatefulWidget{
  const AddMatchCourtDialog({super.key,required this.courts});
  final List<Json> courts;
  @override
  State<AddMatchCourtDialog> createState()=>_AddMatchCourtDialogState();
}
class _AddMatchCourtDialogState extends State<AddMatchCourtDialog>{
  int? selected;
  final price=TextEditingController();
  final form=GlobalKey<FormState>();
  @override
  void dispose(){price.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>AlertDialog(title:const Text('Add court to match'),
    content:widget.courts.isEmpty?const Text('No additional courts available at this venue.'):
      Form(key:form,child:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButtonFormField<int>(value:selected,isExpanded:true,decoration:const InputDecoration(labelText:'Court'),
          items:widget.courts.map((c)=>DropdownMenuItem(value:number(c['number'])!.toInt(),child:Text('Court '+number(c['number'])!.toInt().toString()))).toList(),
          onChanged:(v)=>setState(()=>selected=v),validator:(v)=>v==null?'Select a court.':null),
        const SizedBox(height:10),TextFormField(controller:price,keyboardType:const TextInputType.numberWithOptions(decimal:true),
          decoration:const InputDecoration(labelText:'Total court price (€)'),validator:(s){
            final n=double.tryParse((s??'').replaceAll(',','.'));return n!=null&&n.isFinite&&n>=0&&n<=10000?null:'Enter a valid price.';}),
      ])),
    actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Cancel')),
      if(widget.courts.isNotEmpty)FilledButton(onPressed:(){if(form.currentState!.validate())Navigator.pop(context,
        {'courtNumber':selected,'price':double.parse(price.text.replaceAll(',','.'))});},child:const Text('Continue'))]);
}

class AdminPlayerDetail extends StatefulWidget{
  const AdminPlayerDetail({super.key,required this.session,required this.playerId});
  final Session session;
  final String playerId;
  @override
  State<AdminPlayerDetail> createState()=>_AdminPlayerDetailState();
}
class _AdminPlayerDetailState extends State<AdminPlayerDetail>{
  bool busy=false;
  Future<Json> load()async=>object(await widget.session.request('GET','/user/'+mongoId(widget.playerId)));
  Future<void> change(String path,String title,String desc,Future<void> Function() refresh,{Json? body})async{
    if(busy||!isAdmin(widget.session)||!await confirmAction(context,title,desc))return;
    if(!mounted||busy)return;
    setState(()=>busy=true);
    try{await widget.session.request('POST',path,body:body);await refresh();}
    catch(e){if(mounted)tell(context,safeError(e));await refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> adjust(Json p,Future<void> Function() refresh)async{
    final chosen=await showDialog<double>(context:context,builder:(ctx)=>SimpleDialog(title:const Text('Select new NTRP'),children:[
      for(var i=2;i<=10;i++)SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,i/2),child:Text((i/2).toStringAsFixed(1))),
    ]));
    if(chosen==null||!mounted||chosen==number(p['ntrplvl']))return;
    await change('/admin/adjust-ntrp/'+mongoId(widget.playerId),'Adjust NTRP?',
      'Update '+person(p)+' to '+chosen.toStringAsFixed(1)+'.',refresh,body:{'newLevel':chosen});
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Player management')),
    body:AsyncPage<Json>(load:load,builder:(ctx,p,refresh){
      if(!isAdmin(widget.session))return const EmptyState('Administrator access required.');
      final own=widget.playerId==widget.session.uid,active=flag(p['isActive']);
      return ListView(padding:const EdgeInsets.all(22),children:[
        Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          SectionTitle(person(p),subtitle:string(p['role'])),
          const SizedBox(height:8),StatusPill(active?'Active':'Inactive'),
          const SizedBox(height:10),Text('NTRP '+(number(p['ntrplvl'])?.toStringAsFixed(1)??'—')),
        ])),
        const SizedBox(height:12),OutlinedButton(onPressed:busy?null:()=>adjust(p,refresh),child:const Text('Adjust NTRP')),
        OutlinedButton(onPressed:busy||own?null:()=>change('/admin/player-activation/'+mongoId(widget.playerId),
          active?'Deactivate account?':'Activate account?','This changes the player’s account access.',refresh),
          child:Text(active?'Deactivate player':'Reactivate player')),
      ]);
    }));
}
