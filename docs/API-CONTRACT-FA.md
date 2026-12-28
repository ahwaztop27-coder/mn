# قرارداد API اپ مدیریت

مبنای این قرارداد سورس آرشیو فعلی اسکریپت است. اپ فقط APIهای موجود را مصرف می‌کند.

## احراز هویت
- GET auth.php?action=status
- POST auth.php?action=login با JSON شامل username و password
- POST auth.php?action=logout
- نشست با کوکی PHP حفظ می‌شود. CSRF در ورود و status تحویل داده می‌شود.

## خواندن
- GET admin_data.php?action=appointments: آرایه سوابق نوبت‌ها، فقط برای مدیر واردشده.
- GET admin_data.php?action=config: تنظیمات بدون admin_pass.
- GET public_config.php: تنظیمات عمومی.
- GET api.php?action=get_queue&date=...: صف عمومی.

## عملیات مدیریتی
درخواست‌ها POST هستند و هدر X-CSRF-Token می‌خواهند:
- api.php?action=delete_log با بدنه {"index":0}
- api.php?action=edit_log با بدنه {"index":0,"new_msg":"..."}
- api.php?action=clear_logs با بدنه {}

## محدودیت‌های قطعی API
- داده هر رکورد id دارد، ولی endpoint حذف و ویرایش فقط index می‌پذیرد. اپ پیش از عملیات، فهرست تازه می‌گیرد و شناسه را به اندیس تبدیل می‌کند؛ با این حال این عملیات در صورت تغییر هم‌زمان آرایه روی سرور اتمیک نیست.
- edit_log فقط متن msg را ویرایش می‌کند؛ API ویرایش مستقل نام، موبایل، آدرس، تاریخ، ساعت یا دستگاه وجود ندارد.
- API مدیریتی برای ساخت نوبت از داخل اپ وجود ندارد؛ endpoint ثبت عمومی مشتری جایگزین آن نیست.
- تنظیمات در این نسخه فقط خوانده می‌شوند و تغییر نمی‌کنند.
- هیچ تغییری در هاست یا فایل‌های اسکریپت انجام نمی‌شود.
