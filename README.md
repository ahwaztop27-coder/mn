# اپ مدیریت نوبت‌دهی حاجی‌پور

اپ Native اندروید برای مدیر اصلی سامانه موجود:
`https://nobat.hajipourtechnicalservices.ir`

## اصول معماری
- اسکریپت PHP روی هاست مرجع قطعی اطلاعات است و در این پروژه هیچ تغییری در آن داده نمی‌شود.
- اپ از endpointهای فعلی `auth.php`، `admin_data.php` و `api.php` استفاده می‌کند.
- داده‌ها در اپ یا سرویس جانبی به‌عنوان پایگاه‌داده اصلی ذخیره نمی‌شوند.
- ورود با همان نام کاربری/رمز پنل فعلی انجام می‌شود؛ کوکی نشست و CSRF مطابق قرارداد اسکریپت مدیریت می‌شوند.
- فقط یک مدیر اصلی وجود دارد؛ نقش کارکنان یا اپ جداگانه پرسنل تعریف نشده است.

## APIهای تأییدشده در سورس اسکریپت
- `GET auth.php?action=status`
- `POST auth.php?action=login` با JSON شامل `username` و `password`
- `POST auth.php?action=logout`
- `GET admin_data.php?action=appointments`
- `GET admin_data.php?action=config`
- `POST api.php?action=delete_log` با `index`
- `POST api.php?action=edit_log` با `index` و `new_msg`
- `POST api.php?action=clear_logs`

در درخواست‌های تغییردهنده، هدر `X-CSRF-Token` الزامی است. نشست با کوکی PHP حفظ می‌شود.

**محدودیت مهم:** endpoint فعلی `edit_log` فقط متن پیام/شرح ذخیره‌شده را تغییر می‌دهد؛ API فعلی ویرایش ساختاری فیلدهای مشتری، تاریخ و ساعت را ارائه نمی‌کند. اپ این قابلیت را جعل نمی‌کند.

## ساخت APK
ساخت خودکار از GitHub Actions در مسیر Actions انجام می‌شود. برای ساخت APK بدون Firebase، مقادیر Firebase لازم نیستند.

## اعلان نوبت جدید
اعلان خارج از اپ با یک poller مستقل GitHub Actions طراحی شده است. این سرویس فقط API مدیریت موجود را می‌خواند و هیچ فایلی روی هاست تغییر نمی‌دهد. برای فعال شدن آن باید Secrets مربوط به ورود مدیر و حساب سرویس Firebase در تنظیمات مخزن تعریف شوند. اپ پس از اتصال Firebase به topic با نام `nobat_manager` عضو می‌شود.

هیچ رمز، توکن یا فایل تنظیمات خصوصی سایت نباید در این مخزن قرار گیرد.
