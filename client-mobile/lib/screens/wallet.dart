import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../widgets/design.dart';

class WalletData {
  WalletData(this.balance,this.transactions);
  final num? balance;
  final List<Json> transactions;
}
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key,required this.session});
  final Session session;
  @override
  State<WalletScreen> createState()=>_WalletScreenState();
}
class _WalletScreenState extends State<WalletScreen> {
  bool busy=false;
  Future<WalletData> load()async{
    final results=await Future.wait([
      widget.session.request('GET','/profile/wallet-balance'),
      widget.session.request('GET','/wallet/user/funds'),
    ]);
    final data=objects(results[1]).toList()..sort((a,b)=>string(b['createdAt']).compareTo(string(a['createdAt'])));
    return WalletData(number(object(results[0])['walletBalance']),data);
  }
  Future<void> deposit(Future<void> Function() refresh) async {
    if(busy)return;
    setState(()=>busy=true);
    try{
      final payload=await showModalBottomSheet<Json>(context:context,isScrollControlled:true,useSafeArea:true,builder:(_)=>const DepositSheet());
      if(payload==null||!mounted)return;
      await widget.session.request('POST','/wallet',body:payload);
      if(mounted)tell(context,'Deposit request submitted for approval. No payment was transferred.');
      await refresh();
    }catch(e){if(mounted)tell(context,safeError(e));await refresh();}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override
  Widget build(BuildContext context)=>AsyncPage<WalletData>(load:load,builder:(ctx,data,refresh){
    final pending=data.transactions.any((t)=>t['type']=='deposit'&&t['status']=='pending');
    return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(18),physics:const AlwaysScrollableScrollPhysics(),children:[
      CourtArt(height:190,child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.end,children:[
        const Text('AVAILABLE BALANCE',style:TextStyle(color:Colors.white70,letterSpacing:1.6,fontSize:12,fontWeight:FontWeight.w700)),
        const SizedBox(height:10),Text(money(data.balance),style:const TextStyle(color:Colors.white,fontSize:42,fontWeight:FontWeight.w900)),
        const SizedBox(height:8),const Text('Verified by the server',style:TextStyle(color:ballLime,fontWeight:FontWeight.w700)),
      ])),
      const SizedBox(height:14),FilledButton.icon(onPressed:busy||pending?null:()=>deposit(refresh),icon:const Icon(Icons.add_card),label:Text(pending?'Deposit pending':'Request deposit')),
      const SizedBox(height:14),const Text('Agree on payment with the administrator first. MTC does not transfer money automatically; credit is added when your deposit is confirmed.'),
      const SizedBox(height:24),const SectionTitle('Transactions'),const SizedBox(height:12),
      if(data.transactions.isEmpty)const EmptyState('No wallet transactions yet.',icon:Icons.account_balance_wallet_outlined),
      ...data.transactions.map((t)=>Padding(padding:const EdgeInsets.only(bottom:10),child:Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(human(string(t['type'],'Transaction')),style:const TextStyle(fontWeight:FontWeight.w800))),
          Text(money(t['amount']),style:TextStyle(color:(number(t['amount'])??0)<0?clay:rallyGreen,fontWeight:FontWeight.w800,fontSize:17))]),
        const SizedBox(height:6),
        Row(children:[StatusPill(string(t['status'],'Unknown')),const Spacer(),Text(dateOnly(t['createdAt']),style:const TextStyle(color:Colors.black54,fontSize:12))]),
        if(string(t['note']).isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text(string(t['note']),style:const TextStyle(color:Colors.black54))),
      ])))),
    ]));
  });
}

class DepositSheet extends StatefulWidget {
  const DepositSheet({super.key});
  @override
  State<DepositSheet> createState()=>_DepositSheetState();
}
class _DepositSheetState extends State<DepositSheet>{
  final amount=TextEditingController();
  String method='bizum';
  bool agreed=false;
  @override
  void dispose(){amount.dispose();super.dispose();}
  num? get parsed {
    final s=amount.text.trim().replaceAll(',','.');
    if(!RegExp(r'^\d{1,3}(?:\.\d{1,2})?$').hasMatch(s))return null;
    final n=num.tryParse(s);
    return n!=null&&n>0&&n<=200?n:null;
  }
  @override
  Widget build(BuildContext context)=>Padding(padding:EdgeInsets.only(bottom:MediaQuery.of(context).viewInsets.bottom),child:SingleChildScrollView(
    padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
      const SectionTitle('Request a wallet deposit',subtitle:'Between €0.01 and €200.00'),
      const SizedBox(height:18),TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),
        inputFormatters:[FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),LengthLimitingTextInputFormatter(6)],
        decoration:const InputDecoration(labelText:'Amount',prefixText:'€ '),onChanged:(_)=>setState((){})),
      const SizedBox(height:12),DropdownButtonFormField<String>(value:method,decoration:const InputDecoration(labelText:'Payment method'),
        items:const ['bizum','revolut','paypal','cash'].map((m)=>DropdownMenuItem(value:m,child:Text(m.toUpperCase()))).toList(),
        onChanged:(m)=>setState(()=>method=m??'bizum')),
      CheckboxListTile(contentPadding:EdgeInsets.zero,value:agreed,onChanged:(v)=>setState(()=>agreed=v==true),
        title:const Text('I have arranged the transfer with an administrator. This only requests approval.')),
      FilledButton(onPressed:parsed!=null&&agreed?()=>Navigator.pop(context,{'amount':parsed,'method':method}):null,
        child:const Text('Submit deposit request')),
    ])));
}
