import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../widgets/design.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key,required this.session});
  final Session session;
  @override
  State<NotificationsScreen> createState()=>_NotificationsScreenState();
}
class _NotificationsScreenState extends State<NotificationsScreen>{
  bool busy=false;
  Future<List<Json>> load()async=>objects(await widget.session.request('GET','/notifications'));
  Future<void> mark(List<Json> data,Future<void> Function() refresh)async{
    if(busy)return;
    final ids=data.where((n)=>!flag(n['seen'])&&validId(idOf(n))).map(idOf).take(100).toList();
    if(ids.isEmpty)return;
    setState(()=>busy=true);
    try{await widget.session.request('POST','/notifications/seen',body:{'ids':ids});await refresh();}
    catch(e){if(mounted)tell(context,safeError(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Notifications')),
    body:AsyncPage<List<Json>>(load:load,builder:(ctx,data,refresh)=>RefreshIndicator(onRefresh:refresh,child:ListView(
      physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(18),children:[
        if(data.any((n)=>!flag(n['seen'])))Align(alignment:Alignment.centerRight,child:TextButton(onPressed:busy?null:()=>mark(data,refresh),child:const Text('Mark as read'))),
        if(data.isEmpty)const EmptyState('You’re all caught up.',icon:Icons.notifications_none),
        ...data.map((n)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Expanded(child:Text(string(n['title'],'Community update'),style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800,color:courtGreen))),
            if(!flag(n['seen']))const Icon(Icons.circle,color:rallyGreen,size:10)]),
          const SizedBox(height:6),Text(string(n['description'])),const SizedBox(height:8),
          Text(dateOnly(n['createdAt']),style:const TextStyle(color:Colors.black54,fontSize:12)),
        ])))),
      ]))));
}
