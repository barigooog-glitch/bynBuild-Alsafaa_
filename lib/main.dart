import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  await AppSettings.load();
  runApp(const AlSafaApp());
}

class AppSettings extends ChangeNotifier {
  static final AppSettings instance = AppSettings._();
  AppSettings._();
  late SharedPreferences _prefs;
  bool dark = false, brown = true, persistent = true, silent = true;
  final Map<String, bool> adhan = {for (final p in prayerNames) p: true};
  double latitude = 33.8, longitude = 2.9;
  String city = 'الجزائر';
  static const _channel = MethodChannel('dz.alsafa.app/background');

  static Future<void> load() async {
    final s = instance;
    s._prefs = await SharedPreferences.getInstance();
    s.dark = s._prefs.getBool('dark') ?? false;
    s.brown = s._prefs.getBool('brown') ?? true;
    s.persistent = s._prefs.getBool('persistent') ?? true;
    s.silent = s._prefs.getBool('silent') ?? true;
    s.latitude = s._prefs.getDouble('lat') ?? 33.8;
    s.longitude = s._prefs.getDouble('lon') ?? 2.9;
    s.city = s._prefs.getString('city') ?? 'الجزائر';
    for (final p in prayerNames) {
      s.adhan[p] = s._prefs.getBool('adhan_$p') ?? true;
    }
  }

  Future<void> save() async {
    await _prefs.setBool('dark', dark);
    await _prefs.setBool('brown', brown);
    await _prefs.setBool('persistent', persistent);
    await _prefs.setBool('silent', silent);
    await _prefs.setDouble('lat', latitude);
    await _prefs.setDouble('lon', longitude);
    await _prefs.setString('city', city);
    for (final p in prayerNames) {
      await _prefs.setBool('adhan_$p', adhan[p] ?? true);
    }
    notifyListeners();
  }

  Future<void> setPersistent(bool value) async {
    persistent = value;
    await save();
    await _channel.invokeMethod(value ? 'startService' : 'stopService');
    if (value) await refreshSchedule();
  }

  Future<void> refreshSchedule() async {
    final times = PrayerCalculator.today(latitude, longitude, DateTime.now());
    final alarms = <Map<String, dynamic>>[];
    for (final e in times.entries) {
      if (adhan[e.key] == true) {
        alarms.add({'name': e.key, 'time': e.value.millisecondsSinceEpoch});
      }
    }
    await _channel.invokeMethod('scheduleAlarms', {'alarms': alarms});
    if (persistent) await _channel.invokeMethod('startService');
  }

  Future<void> locate() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw PlatformException(code: 'LOCATION_PERMISSION', message: 'إذن الموقع غير متاح');
    }
    final pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
    );
    latitude = pos.latitude;
    longitude = pos.longitude;
    city = 'موقعي الحالي';
    await save();
    await refreshSchedule();
  }
}

const prayerNames = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

/// حساب شمسي محلي تقريبي (طريقة الزاوية 18° للفجر والعشاء).
/// يمكن لاحقاً إضافة طرق حساب متعددة من صفحة الإعدادات.
class PrayerCalculator {
  static Map<String, DateTime> today(double lat, double lon, DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final n = day.difference(DateTime(date.year, 1, 1)).inDays + 1;
    final gamma = 2 * 3.141592653589793 / 365 * (n - 1);
    final eq = 229.18 * (0.000075 + 0.001868 * math.cos(gamma) -
        0.032077 * math.sin(gamma) - 0.014615 * math.cos(2 * gamma) -
        0.040849 * math.sin(2 * gamma));
    final decl = 0.006918 - 0.399912 * math.cos(gamma) + 0.070257 * math.sin(gamma) -
        0.006758 * math.cos(2 * gamma) + 0.000907 * math.sin(2 * gamma) -
        0.002697 * math.cos(3 * gamma) + 0.00148 * math.sin(3 * gamma);
    final latRad = lat * 3.141592653589793 / 180;
    final noon = 720 - 4 * lon - eq;
    double hourAngle(double altitude) {
      final c = (math.sin(altitude * math.pi / 180) -
          math.sin(latRad) * math.sin(decl)) / (math.cos(latRad) * math.cos(decl));
      final safe = c.clamp(-1.0, 1.0).toDouble();
      return math.acos(safe) * 180 / math.pi * 4;
    }
    DateTime at(double minutes) => day.add(Duration(minutes: minutes.round()));
    final sunrise = hourAngle(-0.833);
    final fajr = hourAngle(-18);
    final asrAlt = math.atan(1 / (1 + math.tan((latRad - decl).abs()))) * 180 / math.pi;
    final asr = hourAngle(asrAlt);
    return {
      'الفجر': at(noon - fajr),
      'الظهر': at(noon),
      'العصر': at(noon + asr),
      'المغرب': at(noon + sunrise),
      'العشاء': at(noon + hourAngle(-17)),
    };
  }
}

class AlSafaApp extends StatefulWidget {
  const AlSafaApp({super.key});
  @override State<AlSafaApp> createState() => _AlSafaAppState();
}
class _AlSafaAppState extends State<AlSafaApp> {
  @override void initState() { super.initState(); AppSettings.instance.addListener(_changed); }
  void _changed() => setState(() {});
  @override void dispose() { AppSettings.instance.removeListener(_changed); super.dispose(); }
  @override Widget build(BuildContext context) {
    final s=AppSettings.instance;
    final seed=s.brown ? const Color(0xff9b7653) : const Color(0xff397c75);
    return MaterialApp(
      debugShowCheckedModeBanner:false, title:'الصفى الإسلامي',
      themeMode:s.dark?ThemeMode.dark:ThemeMode.light,
      theme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:seed, brightness:Brightness.light),useMaterial3:true,scaffoldBackgroundColor:const Color(0xfff8f6f2)),
      darkTheme:ThemeData(colorScheme:ColorScheme.fromSeed(seedColor:seed,brightness:Brightness.dark),useMaterial3:true),
      home:const HomePage(),
    );
  }
}
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override State<HomePage> createState()=>_HomePageState();
}
class _HomePageState extends State<HomePage> {
  Timer? timer; DateTime now=DateTime.now(); Map<String,DateTime> times={};
  @override void initState(){super.initState(); _update(); timer=Timer.periodic(const Duration(seconds:30),(_){_update();});}
  void _update(){setState((){now=DateTime.now();times=PrayerCalculator.today(AppSettings.instance.latitude,AppSettings.instance.longitude,now);});}
  @override void dispose(){timer?.cancel();super.dispose();}
  MapEntry<String,DateTime>? get next {
    for(final e in times.entries){if(e.value.isAfter(now))return e;}
    final tomorrow = PrayerCalculator.today(AppSettings.instance.latitude, AppSettings.instance.longitude, now.add(const Duration(days: 1)));
    return MapEntry('الفجر', tomorrow['الفجر']!);
  }
  @override Widget build(BuildContext context){
    final s=AppSettings.instance; final n=next;
    final remain=n==null?Duration.zero:n.value.difference(now);
    final red=remain.inMinutes<=30;
    return Scaffold(
      appBar:AppBar(title:Row(mainAxisSize:MainAxisSize.min,children:[Image.asset('assets/images/alsafa-app-icon-1024.png',width:34,height:34),const SizedBox(width:8),const Text('الصفى الإسلامي',style:TextStyle(fontWeight:FontWeight.bold))]),centerTitle:true,actions:[IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const SettingsPage())),icon:const Icon(Icons.settings_outlined))]),
      body:ListView(padding:const EdgeInsets.all(18),children:[
        _Glass(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(s.city,style:Theme.of(context).textTheme.titleMedium),
          const SizedBox(height:8),
          Text(DateFormat('EEEE، d MMMM yyyy','ar').format(now),style:Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height:16),
          Text(n?.key??'الفجر',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.bold)),
          const SizedBox(height:5),
          Text('الصلاة القادمة',style:Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height:12),
          Text(n==null?'انتهت صلوات اليوم':'${remain.inHours.toString().padLeft(2,'0')}:${(remain.inMinutes%60).toString().padLeft(2,'0')}:${(remain.inSeconds%60).toString().padLeft(2,'0')}',style:TextStyle(fontSize:34,fontWeight:FontWeight.w700,color:red?Colors.red:Theme.of(context).colorScheme.primary)),
          const SizedBox(height:5),const Text('الوقت المتبقي'),
        ])),
        const SizedBox(height:18),
        Text('مواقيت الصلاة',style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.bold)),
        const SizedBox(height:10),
        ...times.entries.map((e)=>_Glass(child:Row(children:[Icon(Icons.access_time,color:Theme.of(context).colorScheme.primary),const SizedBox(width:12),Expanded(child:Text(e.key,style:const TextStyle(fontWeight:FontWeight.w600))),Text(DateFormat('HH:mm').format(e.value),style:const TextStyle(fontWeight:FontWeight.bold))]))),
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:()async{try{await s.refreshSchedule();if(s.persistent){} }catch(e){_msg('$e');}},icon:const Icon(Icons.refresh),label:const Text('تحديث مواقيت الصلاة')),
        OutlinedButton.icon(onPressed:()async{try{await s.locate();_update();_msg('تم تحديث الموقع وإعادة جدولة التنبيهات');}catch(e){_msg('تعذر تحديد الموقع: $e');}},icon:const Icon(Icons.my_location),label:const Text('استخدام موقعي الحالي')),
      ]),
    );
  }
  void _msg(String m)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(m)));
}
class _Glass extends StatelessWidget {
  final Widget child; const _Glass({required this.child});
  @override Widget build(BuildContext context)=>Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(17),decoration:BoxDecoration(color:Theme.of(context).colorScheme.surface.withValues(alpha: .78),borderRadius:BorderRadius.circular(22),border:Border.all(color:Theme.of(context).colorScheme.outline.withValues(alpha: .15)),boxShadow:[BoxShadow(color:Colors.black.withValues(alpha: .04),blurRadius:18,offset:const Offset(0,7))]),child:child);
}
class SettingsPage extends StatefulWidget {const SettingsPage({super.key});@override State<SettingsPage> createState()=>_SettingsPageState();}
class _SettingsPageState extends State<SettingsPage>{
  final s=AppSettings.instance;
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('الإعدادات')),body:ListView(padding:const EdgeInsets.all(16),children:[
    SwitchListTile(title:const Text('الوضع المظلم'),value:s.dark,onChanged:(v)async{s.dark=v;await s.save();setState((){});}),
    SwitchListTile(title:const Text('اللون البني الفاتح'),value:s.brown,onChanged:(v)async{s.brown=v;await s.save();setState((){});}),
    const Divider(),
    SwitchListTile(title:const Text('الإشعار الدائم'),subtitle:const Text('يعرض الصلاة القادمة والعد التنازلي'),value:s.persistent,onChanged:(v)async{try{await s.setPersistent(v);setState((){});}catch(e){_toast('تعذر تغيير الخدمة: $e');}}),
    SwitchListTile(title:const Text('إشعارات الصلاة بدون صوت'),value:s.silent,onChanged:(v)async{s.silent=v;await s.save();setState((){});}),
    const Padding(padding:EdgeInsets.symmetric(vertical:12),child:Text('الأذان التلقائي لكل صلاة',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17))),
    ...prayerNames.map((p)=>SwitchListTile(title:Text(p),value:s.adhan[p]??true,onChanged:(v)async{s.adhan[p]=v;await s.save();await s.refreshSchedule();setState((){});})),
    const SizedBox(height:12),
    FilledButton.icon(onPressed:()async{try{await const MethodChannel('dz.alsafa.app/background').invokeMethod('testNotification');_toast('تم إرسال طلب اختبار الإشعار');}catch(e){_toast('$e');}},icon:const Icon(Icons.notifications_active_outlined),label:const Text('اختبار الإشعار')),
    const SizedBox(height:8),
    OutlinedButton.icon(onPressed:()async{try{await const MethodChannel('dz.alsafa.app/background').invokeMethod('openExactAlarmSettings');}catch(e){_toast('$e');}},icon:const Icon(Icons.alarm),label:const Text('إعدادات التنبيهات الدقيقة')),
    const SizedBox(height:8),
    OutlinedButton.icon(onPressed:()async{try{await const MethodChannel('dz.alsafa.app/background').invokeMethod('openAppSettings');}catch(e){_toast('$e');}},icon:const Icon(Icons.settings),label:const Text('إعدادات التطبيق والأذونات')),
    const Padding(padding:EdgeInsets.only(top:20),child:Text('ملاحظة: دقة المواقيت تعتمد حالياً حساباً شمسياً افتراضياً (فجر 18° وعشاء 17°). راجعها مع تقويم محلي موثوق قبل الاعتماد عليها.')),
  ]));
  void _toast(String m)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(m)));
}
