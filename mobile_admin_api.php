<?php
/**
 * Mobile-native admin bridge for Nobat Modular 2.1.0.
 * Upload this new file beside admin.php. Existing script files remain untouched.
 */
require_once __DIR__ . '/core/bootstrap.php';
header('Cache-Control: no-store, private');
header('Content-Type: application/json; charset=utf-8');
function mob_in(): array { $v=json_decode(file_get_contents('php://input'),true); return is_array($v)?$v:[]; }
function mob_ok(array $v=[]): void { nobat_json(array_merge(['status'=>'ok'],$v)); }
function mob_fail(string $m,int $c=400): void { nobat_json(['status'=>'error','error'=>$m],$c); }
function mob_post(): void { if($_SERVER['REQUEST_METHOD']!=='POST') mob_fail('روش درخواست نامعتبر است.',405); }
function mob_json_file(string $f,array $d=[]): array { $v=nobat_read_json($f,$d); return is_array($v)?array_merge($d,$v):$d; }

$a=(string)($_GET['action']??'');
if($a==='health'){ if(!nobat_is_admin())mob_fail('ابتدا وارد پنل مدیریت شوید.',401); mob_ok(['bridge_version'=>'1.0.0','core_version'=>defined('NOBAT_CORE_VERSION')?NOBAT_CORE_VERSION:'']); }
nobat_require_admin(in_array($a,['sms_save','safir_save','safir_test','appointment_update'],true));

if($a==='sms_get'){mob_ok(['settings'=>mob_json_file('sms_config.json',['active'=>'false','signature'=>'','message_text'=>''])]);}
if($a==='sms_save'){
 mob_post();$in=mob_in();$old=mob_json_file('sms_config.json',['active'=>'false','signature'=>'','message_text'=>'']);
 $v=['active'=>!empty($in['active'])?'true':'false','signature'=>trim((string)($in['signature']??$old['signature'])),'message_text'=>(string)($in['message_text']??$old['message_text'])];
 if(!nobat_write_json('sms_config.json',$v))mob_fail('ذخیره تنظیمات پیامک ناموفق بود.',500);mob_ok(['message'=>'تنظیمات پیامک ذخیره شد.']);
}
if($a==='sms_credit'){
 $v=mob_json_file('sms_config.json',['signature'=>'']);if(empty($v['signature']))mob_fail('ابتدا امضای پارس‌گرین را ثبت کنید.');
 $url='https://sms.parsgreen.ir/UrlService/GetCredit.ashx?signature='.rawurlencode((string)$v['signature']);
 $res=@file_get_contents($url,false,stream_context_create(['http'=>['timeout'=>12]]));
 if($res===false||!is_numeric(trim($res)))mob_fail('دریافت اعتبار پارس‌گرین ناموفق بود.',502);
 mob_ok(['credit'=>(float)trim($res),'credit_text'=>number_format((float)trim($res)).' ریال']);
}
if($a==='safir_get'){mob_ok(['settings'=>mob_json_file('safir_config.json',['api_key'=>'','bot_id'=>'','active'=>'true','message_text'=>''])]);}
if($a==='safir_save'){
 mob_post();$in=mob_in();$old=mob_json_file('safir_config.json',['api_key'=>'','bot_id'=>'','active'=>'true','message_text'=>'']);
 $key=trim((string)($in['api_key']??''));$v=['api_key'=>$key!==''?$key:(string)$old['api_key'],'bot_id'=>(int)($in['bot_id']??$old['bot_id']??0),'active'=>!empty($in['active'])?'true':'false','message_text'=>(string)($in['message_text']??$old['message_text']??'')];
 if($v['api_key']===''||$v['bot_id']<=0)mob_fail('کلید API و شناسه ربات معتبر الزامی است.');
 if(!nobat_write_json('safir_config.json',$v))mob_fail('ذخیره تنظیمات سفیر بله ناموفق بود.',500);mob_ok(['message'=>'تنظیمات سفیر بله ذخیره شد.']);
}
if($a==='safir_test'){
 mob_post();$in=mob_in();$phone=preg_replace('/[^0-9]/','',(string)($in['phone']??''));if(!preg_match('/^989\d{9}$/',$phone))mob_fail('شماره باید با قالب 989xxxxxxxxx باشد.');
 $v=mob_json_file('safir_config.json',['api_key'=>'','bot_id'=>'','message_text'=>'']);if(empty($v['api_key'])||empty($v['bot_id']))mob_fail('تنظیمات سفیر بله کامل نیست.');
 if(!function_exists('curl_init'))mob_fail('افزونه cURL فعال نیست.',500);
 $payload=['request_id'=>bin2hex(random_bytes(8)),'bot_id'=>(int)$v['bot_id'],'phone_number'=>$phone,'message_data'=>['message'=>['text'=>(string)$v['message_text']]]];
 $ch=curl_init('https://safir.bale.ai/api/v3/send_message');curl_setopt_array($ch,[CURLOPT_HTTPHEADER=>['api-access-key: '.$v['api_key'],'Content-Type: application/json'],CURLOPT_RETURNTRANSFER=>true,CURLOPT_POST=>true,CURLOPT_POSTFIELDS=>json_encode($payload),CURLOPT_CONNECTTIMEOUT=>10,CURLOPT_TIMEOUT=>25]);
 $body=curl_exec($ch);$http=(int)curl_getinfo($ch,CURLINFO_HTTP_CODE);$err=curl_error($ch);curl_close($ch);$out=json_decode((string)$body,true);
 if($http===200&&!empty($out['message_id']))mob_ok(['message'=>'پیام آزمایشی ارسال شد.','message_id'=>$out['message_id']]);
 mob_fail((string)($out['error_data'][0]['description']??($err?:'ارسال آزمایشی ناموفق بود؛ HTTP '.$http)),502);
}
if($a==='balad_get'){$v=mob_json_file('storage/balad-map-settings.json',[]);mob_ok(['public_key'=>(string)($v['public_key']??''),'private_key_configured'=>!empty($v['private_key'])]);}
if($a==='appointment_update'){
 mob_post();if(!nobat_plugin_enabled('appointments'))mob_fail('افزونه نوبت‌دهی غیرفعال است.',503);
 $in=mob_in();$id=(string)($in['id']??'');$fields=$in['fields']??null;if($id===''||!is_array($fields))mob_fail('شناسه یا اطلاعات نوبت معتبر نیست.');
 $lock=fopen(NOBAT_ROOT.'/.appointments.lock','c+');if(!$lock||!flock($lock,LOCK_EX))mob_fail('قفل اطلاعات نوبت در دسترس نیست.',503);
 $rows=nobat_read_json('appointments.json',[]);$found=false;$allowed=['msg','date_only','selected_hour','address','location_lat','location_lng','map_link'];
 foreach($rows as &$row){if((string)($row['id']??'')===$id){foreach($allowed as $k)if(array_key_exists($k,$fields))$row[$k]=$fields[$k];$found=true;break;}}unset($row);
 $saved=$found?nobat_write_json('appointments.json',$rows):false;flock($lock,LOCK_UN);fclose($lock);
 if(!$found)mob_fail('نوبت پیدا نشد.',404);if(!$saved)mob_fail('ذخیره تغییرات ناموفق بود.',500);mob_ok(['message'=>'اطلاعات نوبت به‌روزرسانی شد.']);
}
mob_fail('عملیات موبایل شناخته نشد.',404);
