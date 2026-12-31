import 'package:flutter/material.dart';
import '../core/api.dart';

const courtGreen = Color(0xFF123C30);
const rallyGreen = Color(0xFF22664D);
const ballLime = Color(0xFFD4F649);
const clay = Color(0xFFBC684E);
const paper = Color(0xFFF4F5EF);

ThemeData mtcTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: rallyGreen, brightness: Brightness.light,
    primary: courtGreen, secondary: clay, surface: Colors.white);
  return ThemeData(
    useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: paper,
    fontFamily: 'Roboto',
    appBarTheme: const AppBarTheme(backgroundColor: paper, foregroundColor: courtGreen, elevation: 0),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: Colors.white, border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFD5DED4))),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      minimumSize: const Size(0, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: ballLime),
  );
}
Duration motion(BuildContext context, [int ms = 260]) =>
  MediaQuery.of(context).disableAnimations ? Duration.zero : Duration(milliseconds: ms);

class CourtArt extends StatelessWidget {
  const CourtArt({super.key, this.height=180, this.child});
  final double height;
  final Widget? child;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(height: height, width: double.infinity, child: Stack(fit: StackFit.expand, children: [
      const ColoredBox(color: courtGreen),
      CustomPaint(painter: _CourtPainter()),
      if (child != null) Padding(padding: const EdgeInsets.all(22), child: child),
    ])),
  );
}
class _CourtPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF408667)..strokeWidth = 1.5..style = PaintingStyle.stroke;
    canvas.save();
    canvas.translate(size.width * .91, size.height * .44);
    canvas.rotate(-.43);
    final rect = Rect.fromCenter(center: Offset.zero, width: size.width*.62, height: size.height*1.65);
    canvas.drawRect(rect, paint);
    canvas.drawRect(rect.deflate(12), paint);
    canvas.drawLine(Offset(rect.left, 0), Offset(rect.right, 0), paint);
    canvas.drawLine(Offset(rect.left, -rect.height*.25), Offset(rect.right, -rect.height*.25), paint);
    canvas.drawLine(Offset(rect.left, rect.height*.25), Offset(rect.right, rect.height*.25), paint);
    canvas.drawLine(Offset(0, -rect.height*.25), Offset(0, rect.height*.25), paint);
    canvas.restore();
    final center = Offset(size.width*.85, size.height*.75);
    canvas.drawCircle(center, 27, Paint()..color=ballLime);
    final seam = Paint()..color=const Color(0xFF8DAE16)..style=PaintingStyle.stroke..strokeWidth=2;
    canvas.drawArc(Rect.fromCenter(center:center.translate(-24,0),width:38,height:45),-.9,1.8,false,seam);
    canvas.drawArc(Rect.fromCenter(center:center.translate(24,0),width:38,height:45),2.24,1.8,false,seam);
  }
  @override
  bool shouldRepaint(covariant _CourtPainter oldDelegate) => false;
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding=16});
  final Widget child;
  final double padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE0E6DC))),
    child: child,
  );
}
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800,color:courtGreen)),
    if (subtitle != null) Padding(padding:const EdgeInsets.only(top:4), child:Text(subtitle!,style:const TextStyle(color:Colors.black54))),
  ]);
}
class StatusPill extends StatelessWidget {
  const StatusPill(this.status,{super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final color = switch(status.toLowerCase()) {
      'open' || 'confirmed' || 'paid' || 'active' || 'won' => rallyGreen,
      'full' || 'pending' || 'held' || 'scheduled' => const Color(0xFF845116),
      'cancelled' || 'rejected' || 'lost' => const Color(0xFFAA382E),
      _ => courtGreen,
    };
    return Container(padding:const EdgeInsets.symmetric(horizontal:10,vertical:5),
      decoration:BoxDecoration(color:color.withAlpha(20),borderRadius:BorderRadius.circular(30)),
      child:Text(status.replaceAll('_',' '), style:TextStyle(color:color,fontSize:12,fontWeight:FontWeight.w700)));
  }
}
class EmptyState extends StatelessWidget {
  const EmptyState(this.message,{super.key,this.icon=Icons.sports_tennis});
  final String message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Center(child:Padding(padding:const EdgeInsets.all(32),
    child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:40,color:rallyGreen),const SizedBox(height:12),
      Text(message,textAlign:TextAlign.center,style:const TextStyle(color:Colors.black54))])));
}
class ErrorState extends StatelessWidget {
  const ErrorState(this.error, this.retry,{super.key});
  final Object error;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
    EmptyState(error is ApiFailure ? (error as ApiFailure).message : 'Unable to load this screen.',icon:Icons.cloud_off_outlined),
    OutlinedButton.icon(onPressed:retry,icon:const Icon(Icons.refresh),label:const Text('Try again'))]));
}
void tell(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));
}
String safeError(Object err) => err is ApiFailure ? err.message : err is FormatException ? err.message : 'Something went wrong. Please try again.';
Future<bool> confirmAction(BuildContext context,String title,String message,{String action='Confirm'}) async =>
  await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(title),content:Text(message),actions:[
    TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
    FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(action)),
  ])) == true;

class Appear extends StatelessWidget {
  const Appear({super.key,required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween:Tween(begin:0,end:1),duration:motion(context,320),curve:Curves.easeOutCubic,
    child:child,builder:(ctx,v,c)=>Opacity(opacity:v,child:Transform.translate(offset:Offset(0,10*(1-v)),child:c)));
}

class AsyncPage<T> extends StatefulWidget {
  const AsyncPage({super.key,required this.load,required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext,T,Future<void> Function()) builder;
  @override
  State<AsyncPage<T>> createState()=>_AsyncPageState<T>();
}
class _AsyncPageState<T> extends State<AsyncPage<T>> {
  late Future<T> future;
  @override
  void initState(){super.initState();future=widget.load();}
  Future<void> refresh() async {
    if(!mounted)return;
    final next=widget.load();
    setState(()=>future=next);
    try {await next;}catch(_){}
  }
  @override
  Widget build(BuildContext context)=>FutureBuilder<T>(future:future,builder:(ctx,snap){
    if(snap.connectionState==ConnectionState.waiting && !snap.hasData) return const Center(child:CircularProgressIndicator());
    if(snap.hasError) return ErrorState(snap.error!,refresh);
    if(!snap.hasData) return const Center(child:CircularProgressIndicator());
    return widget.builder(ctx,snap.data as T,refresh);
  });
}

