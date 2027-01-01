import 'dart:io';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

class NobatApi {
  NobatApi._();
  static final instance = NobatApi._();
  static const baseUrl = 'https://nobat.hajipourtechnicalservices.ir/';
  static const _secure = FlutterSecureStorage();
  late Dio dio;
  late PersistCookieJar cookies;
  String? csrf;
  bool ready = false;

  Future<void> init() async {
    if (ready) return;
    final dir = await getApplicationSupportDirectory();
    final cookieDir = Directory('${dir.path}/nobat-session');
    await cookieDir.create(recursive: true);
    cookies = PersistCookieJar(persistSession: true, storage: FileStorage(cookieDir.path));
    dio = Dio(BaseOptions(baseUrl: baseUrl, connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 20), headers: {'Accept': 'application/json'}));
    dio.interceptors.add(CookieManager(cookies));
    csrf = await _secure.read(key: 'csrf');
    ready = true;
  }

  Future<bool> status() async {
    await init();
    try {
      final r = await dio.get('auth.php', queryParameters: {'action': 'status'});
      final d = Map<String,dynamic>.from(r.data as Map);
      if (d['authenticated'] == true) {
        csrf = d['csrf']?.toString();
        if (csrf != null) await _secure.write(key: 'csrf', value: csrf);
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> login(String username, String password) async {
    await init();
    final r = await dio.post('auth.php', queryParameters: {'action':'login'},
      data: {'username':username,'password':password},
      options: Options(contentType: Headers.jsonContentType));
    final d = Map<String,dynamic>.from(r.data as Map);
    if (d['status'] != 'ok' || d['csrf'] == null) {
      throw Exception(d['error'] ?? 'ورود ناموفق بود.');
    }
    csrf = d['csrf'].toString();
    await _secure.write(key: 'csrf', value: csrf);
  }

  Future<void> logout() async {
    await init();
    await dio.post('auth.php', queryParameters: {'action':'logout'},
      options: Options(headers: {'X-CSRF-Token': csrf}));
    await cookies.deleteAll();
    csrf = null;
    await _secure.delete(key: 'csrf');
  }

  Future<List<Map<String,dynamic>>> appointments() async {
    await init();
    late Response<dynamic> r;
    try { r = await dio.get('admin_data.php', queryParameters: {'action':'appointments'}); }
    on DioException catch (e) { if (e.response?.statusCode == 401) throw Exception('نشست مدیریت منقضی شده است؛ دوباره وارد شوید.'); rethrow; }
    if (r.data is! List) throw Exception('پاسخ فهرست نوبت‌ها معتبر نیست.');
    return (r.data as List).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  }

  Future<Map<String,dynamic>> config() async {
    await init();
    try { final r = await dio.get('admin_data.php', queryParameters: {'action':'config'}); return Map<String,dynamic>.from(r.data as Map); }
    on DioException catch (e) { if (e.response?.statusCode == 401) throw Exception('نشست مدیریت منقضی شده است؛ دوباره وارد شوید.'); rethrow; }
  }

  Future<Map<String,dynamic>> _action(String action, Map<String,dynamic> data) async {
    await init();
    if (csrf == null || csrf!.isEmpty) {
      if (!await status()) throw Exception('نشست منقضی شده است؛ دوباره وارد شوید.');
    }
    final r = await dio.post('api.php', queryParameters: {'action':action}, data:data,
      options: Options(headers: {'X-CSRF-Token':csrf}));
    return Map<String,dynamic>.from(r.data as Map);
  }

  Future<int> _currentIndex(dynamic id) async {
    final rows = await appointments();
    return rows.indexWhere((e)=>e['id'].toString()==id.toString());
  }

  Future<void> delete(dynamic id) async {
    final index = await _currentIndex(id);
    if (index < 0) throw Exception('این نوبت دیگر در فهرست نیست؛ تازه‌سازی کنید.');
    final r = await _action('delete_log', {'index':index});
    if (r['status'] != 'ok') throw Exception(r['error'] ?? 'حذف ناموفق بود.');
  }

  Future<void> editMessage(dynamic id, String message) async {
    final index = await _currentIndex(id);
    if (index < 0) throw Exception('این نوبت دیگر در فهرست نیست؛ تازه‌سازی کنید.');
    final r = await _action('edit_log', {'index':index,'new_msg':message});
    if (r['status'] != 'ok') throw Exception(r['error'] ?? 'ویرایش ناموفق بود.');
  }

  Future<void> clearAll() async {
    final r = await _action('clear_logs', {});
    if (r['status'] != 'ok') throw Exception(r['error'] ?? 'پاک‌سازی ناموفق بود.');
  }

  Future<void> saveConfig(Map<String,dynamic> data) async {
    await init();
    final r = await dio.post('save_config.php', data: data,
      options: Options(contentType: Headers.jsonContentType, headers: {'X-CSRF-Token': csrf}));
    if (r.data is! Map || (r.data as Map)['status'] != 'ok') {
      throw Exception((r.data is Map ? (r.data as Map)['msg'] : null) ?? 'ذخیره تنظیمات ناموفق بود.');
    }
  }

  Future<Map<String,dynamic>> _mobile(String action, {Map<String,dynamic>? data}) async {
    await init();
    final r = data == null
      ? await dio.get('mobile_admin_api.php', queryParameters: {'action':action})
      : await dio.post('mobile_admin_api.php', queryParameters: {'action':action}, data:data,
          options: Options(contentType: Headers.jsonContentType, headers: {'X-CSRF-Token':csrf}));
    final m = Map<String,dynamic>.from(r.data as Map);
    if (!r.statusCode!.toString().startsWith('2') || m['status'] != 'ok') {
      throw Exception(m['error'] ?? 'عملیات ناموفق بود.');
    }
    return m;
  }

  Future<List<Map<String,dynamic>>> plugins() async {
    await init();
    final r=await dio.get('plugin_manager.php',queryParameters:{'action':'list'},options:Options(headers:{'X-CSRF-Token':csrf}));
    final m=Map<String,dynamic>.from(r.data as Map);
    if(m['status']!='ok') throw Exception(m['error']??'دریافت افزونه‌ها ناموفق بود.');
    return (m['plugins'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  }

  Future<void> pluginToggle(String id,bool enabled) async {
    await init(); final f=FormData.fromMap({'id':id,'enabled':enabled?'1':'0'});
    final r=await dio.post('plugin_manager.php',queryParameters:{'action':'toggle'},data:f,options:Options(headers:{'X-CSRF-Token':csrf}));
    final m=Map<String,dynamic>.from(r.data as Map); if(m['status']!='ok') throw Exception(m['error']??'تغییر وضعیت افزونه ناموفق بود.');
  }

  Future<void> pluginEdit(String id,String name,String description) async {
    await init(); final f=FormData.fromMap({'id':id,'name':name,'description':description});
    final r=await dio.post('plugin_manager.php',queryParameters:{'action':'edit'},data:f,options:Options(headers:{'X-CSRF-Token':csrf}));
    final m=Map<String,dynamic>.from(r.data as Map); if(m['status']!='ok') throw Exception(m['error']??'ویرایش افزونه ناموفق بود.');
  }

  Future<void> pluginDelete(String id) async {
    await init(); final f=FormData.fromMap({'id':id});
    final r=await dio.post('plugin_manager.php',queryParameters:{'action':'delete'},data:f,options:Options(headers:{'X-CSRF-Token':csrf}));
    final m=Map<String,dynamic>.from(r.data as Map); if(m['status']!='ok') throw Exception(m['error']??'حذف افزونه ناموفق بود.');
  }

  Future<void> pluginInstall(String filename, List<int> bytes) async {
    await init(); final f=FormData.fromMap({'plugin_zip':MultipartFile.fromBytes(bytes,filename:filename)});
    final r=await dio.post('plugin_manager.php',queryParameters:{'action':'install'},data:f,options:Options(headers:{'X-CSRF-Token':csrf},receiveTimeout:const Duration(minutes:2),sendTimeout:const Duration(minutes:2)));
    final m=Map<String,dynamic>.from(r.data as Map); if(m['status']!='ok') throw Exception(m['error']??'نصب افزونه ناموفق بود.');
  }

  Future<Map<String,dynamic>> testMessenger(String type,String token,String chatId) async {
    final r=await _action('test_'+type,{'token':token,'chat_id':chatId});
    if(r['status']!='ok') throw Exception(r['error']??'تست اتصال ناموفق بود.');
    return r;
  }

  Future<Map<String,dynamic>> baladSettings() async => _mobile('balad_get');
  Future<Map<String,dynamic>> baladSave(String publicKey,String privateKey) async {
    await _action('balad_save_settings',{'public_key':publicKey,'private_key':privateKey}); return {'status':'ok'};
  }
  Future<Map<String,dynamic>> baladTest() async => _action('balad_test_connection',{});

  Future<Map<String,dynamic>> smsSettings() async => (await _mobile('sms_get'))['settings'] as Map<String,dynamic>;
  Future<Map<String,dynamic>> smsSave(bool active,String signature,String message) async =>
    _mobile('sms_save',data:{'active':active,'signature':signature,'message_text':message});
  Future<Map<String,dynamic>> smsCredit() async => _mobile('sms_credit');

  Future<Map<String,dynamic>> safirSettings() async => (await _mobile('safir_get'))['settings'] as Map<String,dynamic>;
  Future<Map<String,dynamic>> safirSave(bool active,String key,String botId,String message) async =>
    _mobile('safir_save',data:{'active':active,'api_key':key,'bot_id':int.tryParse(botId)??0,'message_text':message});
  Future<Map<String,dynamic>> safirTest(String phone) async => _mobile('safir_test',data:{'phone':phone});

  Future<void> updateAppointment(String id,Map<String,dynamic> fields) async {
    await _mobile('appointment_update',data:{'id':id,'fields':fields});
  }
}
