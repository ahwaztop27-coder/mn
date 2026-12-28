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
}
