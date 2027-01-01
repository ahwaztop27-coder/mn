import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'api.dart';
import 'admin_pages.dart';

const navy = Color(0xFF14283D);
const teal = Color(0xFF087F75);
final snackKey = GlobalKey<ScaffoldMessengerState>();
final refreshSignal = ValueNotifier<int>(0);
String? managerFcmToken;
bool firebaseReady = false;

Future<void> initPush() async {
  const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  const appId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  const sender = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  const project = String.fromEnvironment('FIREBASE_PROJECT_ID');
  if ([apiKey, appId, sender, project].any((v) => v.isEmpty)) return;
  await Firebase.initializeApp(options: FirebaseOptions(apiKey: apiKey, appId: appId, messagingSenderId: sender, projectId: project));
  await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
  firebaseReady = true;
  managerFcmToken = await FirebaseMessaging.instance.getToken();
  FirebaseMessaging.instance.onTokenRefresh.listen((token) {
    managerFcmToken = token;
    snackKey.currentState?.showSnackBar(const SnackBar(content: Text('شناسه اعلان این گوشی تغییر کرد؛ Secret گیت‌هاب را به‌روزرسانی کنید.')));
  });
  FirebaseMessaging.onMessage.listen((m) {
    final title = m.notification?.title ?? 'نوبت جدید';
    final body = m.notification?.body ?? 'یک نوبت جدید ثبت شده است.';
    snackKey.currentState?.showSnackBar(SnackBar(content: Text(title + '\n' + body),
      duration: const Duration(seconds: 7),
      action: SnackBarAction(label: 'تازه‌سازی', onPressed: () => refreshSignal.value++)));
  });
  FirebaseMessaging.onMessageOpenedApp.listen((_) => refreshSignal.value++);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NobatApi.instance.init();
  try { await initPush(); } catch (_) {}
  // Show Flutter build failures on-screen instead of the opaque grey release ErrorWidget.
  ErrorWidget.builder = (FlutterErrorDetails details) => Directionality(
    textDirection: TextDirection.rtl,
    child: Container(
      color: const Color(0xFFFFF3F3),
      alignment: Alignment.topRight,
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: SelectableText(
          'خطا در نمایش این صفحه\\n${details.exceptionAsString()}',
          style: const TextStyle(color: Color(0xFF9B1C1C), fontSize: 14),
        ),
      ),
    ),
  );
  runApp(const ManagerApp());
}

class ManagerApp extends StatelessWidget {
  const ManagerApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'مدیریت نوبت‌دهی حاجی‌پور',
    debugShowCheckedModeBanner: false,
    scaffoldMessengerKey: snackKey,
    theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: teal),
      scaffoldBackgroundColor: const Color(0xFFF3F6F9),
      appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white),
      cardTheme: CardThemeData(color: Colors.white, elevation: 1, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)))),
    builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    home: const SessionGate());
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override
  State<SessionGate> createState() => _SessionGateState();
}
class _SessionGateState extends State<SessionGate> {
  bool? logged;
  @override
  void initState() { super.initState(); NobatApi.instance.status().then((v) { if (mounted) setState(() => logged = v); }); }
  @override
  Widget build(BuildContext context) {
    if (logged == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return logged! ? const Dashboard() : LoginPage(onSuccess: () => setState(() => logged = true));
  }
}

class LoginPage extends StatefulWidget {
  final VoidCallback onSuccess;
  const LoginPage({super.key, required this.onSuccess});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final user = TextEditingController(text: 'admin'), pass = TextEditingController();
  bool busy = false, hidden = true;
  String? error;
  Future<void> submit() async {
    if (busy) return;
    setState(() { busy = true; error = null; });
    try { await NobatApi.instance.login(user.text.trim(), pass.text); widget.onSuccess(); }
    catch (e) { setState(() => error = e.toString().replaceFirst('Exception: ', '')); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  void dispose() { user.dispose(); pass.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const CircleAvatar(radius: 34, backgroundColor: navy,
                        child: Icon(Icons.admin_panel_settings, color: Colors.white, size: 36)),
                      const SizedBox(height: 18),
                      const Text('مدیریت نوبت‌دهی', textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: navy)),
                      const SizedBox(height: 6),
                      const Text('ورود مدیر اصلی خدمات فنی حاجی‌پور', textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.blueGrey)),
                      const SizedBox(height: 26),
                      TextField(controller: user, textDirection: TextDirection.ltr,
                        decoration: const InputDecoration(labelText: 'نام کاربری', prefixIcon: Icon(Icons.person_outline))),
                      const SizedBox(height: 14),
                      TextField(controller: pass, obscureText: hidden, textDirection: TextDirection.ltr,
                        onSubmitted: (_) => submit(),
                        decoration: InputDecoration(labelText: 'رمز عبور پنل فعلی',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            onPressed: () => setState(() => hidden = !hidden),
                            icon: Icon(hidden ? Icons.visibility : Icons.visibility_off)))),
                      if (error != null) Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(error!, style: const TextStyle(color: Colors.red))),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: busy ? null : submit,
                        icon: busy
                          ? const SizedBox(width: 18, height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.login),
                        label: const Text('ورود امن')),
                      const SizedBox(height: 12),
                      const Text('از همان نام کاربری و رمز عبور پنل وب استفاده کنید.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.blueGrey)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}
class _DashboardState extends State<Dashboard> with WidgetsBindingObserver {
  List<Map<String,dynamic>> rows = [];
  Map<String,dynamic> config = {};
  bool loading = true;
  String query = '';
  String? error;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) { if (mounted) refresh(silent:true); });
    refreshSignal.addListener(onPush);
  }
  void onPush() { if (mounted) refresh(silent:true); }
  @override
  void dispose() { timer?.cancel(); refreshSignal.removeListener(onPush); WidgetsBinding.instance.removeObserver(this); super.dispose(); }
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) { if (s == AppLifecycleState.resumed) refresh(silent:true); }
  Future<void> refresh({bool silent=false}) async {
    if (!silent && mounted) setState(() { loading=true; error=null; });
    try {
      final result = await Future.wait([NobatApi.instance.appointments(), NobatApi.instance.config()]);
      if (!mounted) return;
      setState(() { rows=result[0] as List<Map<String,dynamic>>; config=result[1] as Map<String,dynamic>; loading=false; error=null; });
    } catch (e) {
      if (!mounted) return;
      setState(() { loading=false; error=e.toString().replaceFirst('Exception: ',''); });
      if (error!.contains('ابتدا وارد') || error!.contains('نشست')) {
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SessionGate()), (_) => false);
      }
    }
  }
  List<Booking> get bookings {
    final counts=<String,int>{}; final result=<Booking>[];
    for (final row in rows) { final d=(row['date_only']??'').toString(); counts[d]=(counts[d]??0)+1; result.add(Booking(row,counts[d]!)); }
    final q=query.trim().toLowerCase();
    final filtered=q.isEmpty?result:result.where((b)=>(b.name+' '+b.phone+' '+b.date+' '+b.message+' '+b.device).toLowerCase().contains(q)).toList();
    return filtered.reversed.toList();
  }
  void toast(String s,{bool bad=false}) => snackKey.currentState?.showSnackBar(SnackBar(content:Text(s),backgroundColor:bad?Colors.red.shade700:teal));
  Future<void> showPushToken() async {
    if (!firebaseReady) { toast('اعلان Firebase هنوز برای این نسخه فعال نشده است.', bad:true); return; }
    final token = managerFcmToken ?? (await FirebaseMessaging.instance.getToken());
    if (!mounted) return;
    if (token == null || token.isEmpty) {
      toast('اعلان Firebase هنوز تنظیم نشده است؛ ابتدا تنظیمات Firebase را تکمیل و APK جدید را نصب کنید.', bad:true);
      return;
    }
    await showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('شناسه اعلان این گوشی'),
      content:SelectableText(token,textDirection:TextDirection.ltr),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('بستن')),
        FilledButton.icon(onPressed:() async { await Clipboard.setData(ClipboardData(text:token)); if(ctx.mounted) Navigator.pop(ctx); toast('شناسه اعلان کپی شد؛ آن را در Secret گیت‌هاب ثبت کنید.'); },icon:const Icon(Icons.copy),label:const Text('کپی شناسه'))
      ]));
  }
  Future<void> logout() async {
    try { await NobatApi.instance.logout(); } catch (_) {}
    if (mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const SessionGate()), (_) => false);
  }
  Future<void> deleteBooking(Booking b) async {
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('حذف نوبت'),content:Text('نوبت '+b.number.toString()+' برای '+b.name+' حذف شود؟ این عملیات برگشت‌پذیر نیست.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))]));
    if (yes!=true) return;
    try { await NobatApi.instance.delete(b.row['id']); await refresh(); toast('نوبت حذف شد.'); }
    catch(e) { toast(e.toString().replaceFirst('Exception: ',''),bad:true); }
  }
  Future<void> editBooking(Booking b) async {
    final message=TextEditingController(text:b.message);
    final date=TextEditingController(text:(b.row['date_only']??'').toString());
    final hour=TextEditingController(text:(b.row['selected_hour']??'').toString());
    final address=TextEditingController(text:b.address);
    final fields=await showDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('ویرایش جزئیات نوبت'),
      content:SizedBox(width:520,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:message,minLines:5,maxLines:10,decoration:const InputDecoration(labelText:'متن و مشخصات مشتری',border:OutlineInputBorder())),
        const SizedBox(height:10),TextField(controller:date,decoration:const InputDecoration(labelText:'تاریخ رزرو',border:OutlineInputBorder())),
        const SizedBox(height:10),TextField(controller:hour,decoration:const InputDecoration(labelText:'ساعت رزرو',border:OutlineInputBorder())),
        const SizedBox(height:10),TextField(controller:address,minLines:2,maxLines:4,decoration:const InputDecoration(labelText:'نشانی مشتری',border:OutlineInputBorder())),
      ]))),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,{'msg':message.text,'date_only':date.text,'selected_hour':hour.text,'address':address.text}),child:const Text('ذخیره تغییرات'))]));
    if(fields==null){message.dispose();date.dispose();hour.dispose();address.dispose();return;}
    try { await NobatApi.instance.updateAppointment(b.row['id'].toString(),fields); await refresh(); toast('جزئیات نوبت به‌روزرسانی شد.'); }
    catch(e) { toast(e.toString().replaceFirst('Exception: ',''),bad:true); }
    message.dispose();date.dispose();hour.dispose();address.dispose();
  }
  Future<void> clearAll() async {
    final c=TextEditingController();
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('پاک‌سازی همه سوابق'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[const Text('تمام نوبت‌های ثبت‌شده در سامانه اصلی حذف می‌شوند. برای تأیید عبارت حذف همه را وارد کنید.'),const SizedBox(height:12),TextField(controller:c)]),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('انصراف')),FilledButton(onPressed:()=>Navigator.pop(ctx,c.text.trim()=='حذف همه'),child:const Text('حذف همه'))]));
    c.dispose(); if(yes!=true)return;
    try { await NobatApi.instance.clearAll(); await refresh(); toast('همه سوابق حذف شدند.'); }
    catch(e) { toast(e.toString().replaceFirst('Exception: ',''),bad:true); }
  }
  @override
  Widget build(BuildContext context) {
    final items=bookings;
    return Scaffold(appBar:AppBar(
      title:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('مدیریت نوبت‌ها',style:TextStyle(fontWeight:FontWeight.w900)),
        Text((config['site_title']??'خدمات فنی حاجی‌پور').toString(),style:const TextStyle(fontSize:11,color:Colors.white70))]),
      actions:[IconButton(onPressed:()=>openAdminPage(context,'مدیریت کامل سامانه',const AdminTools()),tooltip:'همه امکانات مدیریت',icon:const Icon(Icons.dashboard_customize)),IconButton(onPressed:()=>refresh(),tooltip:'تازه‌سازی',icon:const Icon(Icons.refresh)),
        PopupMenuButton<String>(onSelected:(v){if(v=='clear')clearAll();if(v=='logout')logout();if(v=='push')showPushToken();},
          itemBuilder:(_)=>const[PopupMenuItem(value:'push',child:Text('نمایش شناسه اعلان این گوشی')),PopupMenuItem(value:'clear',child:Text('پاک‌سازی کامل سوابق')),PopupMenuItem(value:'logout',child:Text('خروج از حساب'))])]),
      body:loading?const Center(child:CircularProgressIndicator()):RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(14),children:[
        if(error!=null) Card(color:Colors.red.shade50,child:Padding(padding:const EdgeInsets.all(12),child:Text(error!,style:const TextStyle(color:Colors.red)))),
        Row(children:[
          Expanded(child:StatCard('کل نوبت‌ها',rows.length.toString(),Icons.event_note,teal)),
          const SizedBox(width:8),
          Expanded(child:StatCard('روزهای دارای نوبت',rows.map((e)=>e['date_only']).toSet().length.toString(),Icons.calendar_month,navy))]),
        const SizedBox(height:14),
        TextField(onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(hintText:'جستجو نام، موبایل، تاریخ یا شرح...',prefixIcon:const Icon(Icons.search),filled:true,fillColor:Colors.white,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none))),
        const SizedBox(height:14),
        Row(children:[const Expanded(child:Text('سوابق نوبت‌ها',style:TextStyle(fontSize:17,fontWeight:FontWeight.w900))),Text(items.length.toString()+' مورد',style:const TextStyle(color:Colors.blueGrey))]),
        const SizedBox(height:8),
        if(items.isEmpty) const Padding(padding:EdgeInsets.all(35),child:Center(child:Text('نوبتی برای نمایش وجود ندارد.'))),
        ...items.map((b)=>Card(margin:const EdgeInsets.only(bottom:9),child:ListTile(
          onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>BookingDetail(booking:b,onDelete:()=>deleteBooking(b),onEdit:()=>editBooking(b)))).then((_)=>refresh(silent:true)),
          leading:CircleAvatar(backgroundColor:const Color(0xFFE5F3F1),child:Text(b.number.toString(),style:const TextStyle(color:teal,fontWeight:FontWeight.w900))),
          title:Text(b.name,style:const TextStyle(fontWeight:FontWeight.w800)),
          subtitle:Text((b.phone.isEmpty?'بدون شماره تماس':b.phone)+'\n'+b.date+'  •  '+b.hour,style:const TextStyle(height:1.6)),
          isThreeLine:true,trailing:const Icon(Icons.chevron_left)))),
        const SizedBox(height:24),
        const Text('به‌روزرسانی خودکار هنگام باز بودن اپ: هر ۳۰ ثانیه',textAlign:TextAlign.center,style:TextStyle(color:Colors.blueGrey,fontSize:11))
      ])));
  }
}

class StatCard extends StatelessWidget {
  final String label,value; final IconData icon; final Color color;
  const StatCard(this.label,this.value,this.icon,this.color,{super.key});
  @override
  Widget build(BuildContext context)=>Card(child:Padding(padding:const EdgeInsets.all(15),child:Column(children:[
    Icon(icon,color:color),const SizedBox(height:5),Text(value,style:const TextStyle(fontSize:22,fontWeight:FontWeight.w900)),
    Text(label,style:const TextStyle(fontSize:11,color:Colors.blueGrey))])));
}

class BookingDetail extends StatelessWidget {
  final Booking booking; final VoidCallback onDelete,onEdit;
  const BookingDetail({super.key,required this.booking,required this.onDelete,required this.onEdit});
  Future<void> open(String value) async { final u=Uri.tryParse(value); if(u!=null) await launchUrl(u,mode:LaunchMode.externalApplication); }
  @override
  Widget build(BuildContext context) {
    final row=booking.row, lat=row['location_lat'],lng=row['location_lng'];
    final raw=(row['map_link']??'').toString();
    final map=raw.startsWith('http')?raw:(lat!=null&&lng!=null?'https://balad.ir/location?latitude='+lat.toString()+'&longitude='+lng.toString()+'&zoom=16.5':'');
    return Scaffold(appBar:AppBar(title:Text('جزئیات نوبت '+booking.number.toString()),
      actions:[PopupMenuButton<String>(onSelected:(v){if(v=='edit')onEdit();if(v=='delete')onDelete();},
        itemBuilder:(_)=>const[PopupMenuItem(value:'edit',child:Text('ویرایش جزئیات نوبت')),PopupMenuItem(value:'delete',child:Text('حذف نوبت'))])]),
      body:ListView(padding:const EdgeInsets.all(15),children:[
        Card(child:Padding(padding:const EdgeInsets.all(17),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(booking.name,style:const TextStyle(fontSize:21,fontWeight:FontWeight.w900)),
          Text(booking.phone,textDirection:TextDirection.ltr,style:const TextStyle(color:Colors.blueGrey)),
          const Divider(height:25),
          detailLine('شماره نوبت',booking.number.toString()),detailLine('تاریخ',booking.date),
          detailLine('ساعت',booking.hour),detailLine('آدرس',booking.address),
          if(booking.phone.isNotEmpty) FilledButton.icon(onPressed:()=>open('tel:'+booking.phone),icon:const Icon(Icons.call),label:const Text('تماس با مشتری')),
          if(map.isNotEmpty) OutlinedButton.icon(onPressed:()=>open(map),icon:const Icon(Icons.map_outlined),label:const Text('موقعیت روی نقشه'))
        ]))),
        Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          const Text('متن کامل ذخیره‌شده در سامانه',style:TextStyle(fontWeight:FontWeight.w900)),
          const SizedBox(height:10),SelectableText(booking.message,style:const TextStyle(height:1.8)),
          const SizedBox(height:10),OutlinedButton.icon(onPressed:onEdit,icon:const Icon(Icons.edit),label:const Text('ویرایش متن'))
        ]))),
        const Padding(padding:EdgeInsets.all(8),child:Text('API فعلی فقط متن ذخیره‌شده را ویرایش می‌کند؛ ویرایش مستقل تاریخ، ساعت یا مشخصات مشتری در سمت سرور وجود ندارد.',style:TextStyle(color:Colors.deepOrange,fontSize:12)))
      ]));
  }
  Widget detailLine(String k,String v)=>Padding(padding:const EdgeInsets.only(bottom:9),child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
    SizedBox(width:85,child:Text(k,style:const TextStyle(color:Colors.blueGrey))),Expanded(child:Text(v.isEmpty?'—':v,style:const TextStyle(fontWeight:FontWeight.w700)))]));
}

class Booking {
  final Map<String,dynamic> row; final int number;
  Booking(this.row,int fallback):number=int.tryParse((row['queue_no']??'').toString())??fallback;
  String get message=>(row['msg']??'').toString();
  String match(String p)=>RegExp(p,multiLine:true,caseSensitive:false).firstMatch(message)?.group(1)?.trim()??'';
  String get name=>match(r'نام\s*[:：]\s*([^\n]+)').isEmpty?'مشتری بدون نام':match(r'نام\s*[:：]\s*([^\n]+)');
  String get phone=>digits(match(r'(?:شماره|تلفن|موبایل)\s*[:：]\s*([+۰-۹٠-٩0-9\-\s]+)').replaceAll(RegExp(r'[^+۰-۹٠-٩0-9]'),''));
  String get date=>(row['date_only']??match(r'تاریخ\s*[:：]\s*([^\n]+)')).toString();
  String get hour=>match(r'ساعت\s*[:：]\s*([^\n]+)').isNotEmpty?match(r'ساعت\s*[:：]\s*([^\n]+)'):(row['selected_hour']??'').toString();
  String get address=>(row['address']??'').toString();
  String get device=>match(r'دستگاه\s*[:：]\s*([^\n]+)');
}
String digits(String value)=>value.replaceAllMapped(RegExp(r'[۰-۹٠-٩]'),(m){
  const fa='۰۱۲۳۴۵۶۷۸۹',ar='٠١٢٣٤٥٦٧٨٩';final c=m[0]!;final i=fa.indexOf(c);return (i>=0?i:ar.indexOf(c)).toString();
});
