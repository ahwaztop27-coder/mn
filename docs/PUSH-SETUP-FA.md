# راه‌اندازی اعلان نوبت جدید

سرویس مستقل هر پنج دقیقه API مدیریتی موجود را می‌خواند و برای شناسه‌های جدید به topic با نام nobat_manager اعلان Firebase Cloud Messaging می‌فرستد. روی هاست نوبت‌دهی هیچ فایل یا تنظیمی تغییر نمی‌کند.

## Secrets در Settings > Secrets and variables > Actions
- NOBAT_ADMIN_USER: نام کاربری مدیر پنل
- NOBAT_ADMIN_PASSWORD: رمز عبور مدیر پنل
- FIREBASE_PROJECT_ID: شناسه پروژه Firebase
- FIREBASE_SERVICE_ACCOUNT_JSON: محتوای JSON حساب سرویس Firebase با مجوز ارسال پیام FCM

برای ساخت APK با اعلان، این سه Secret را نیز ثبت کنید:
- FIREBASE_API_KEY
- FIREBASE_ANDROID_APP_ID
- FIREBASE_MESSAGING_SENDER_ID

مقادیر Firebase را از تنظیمات اپ Android در Firebase Console بردارید. اپ پس از شروع، مجوز اعلان را درخواست می‌کند و عضو topic به نام nobat_manager می‌شود.

## رفتار و محدودیت
- GitHub Actions در این تنظیم هر پنج دقیقه اجرا می‌شود؛ اعلان لحظه‌ای نیست و ممکن است چند دقیقه تأخیر داشته باشد.
- اجرای اول شناسه‌های فعلی را ثبت می‌کند و برای سوابق قدیمی اعلان نمی‌فرستد.
- شناسه‌های ارسال‌شده برای جلوگیری از تکرار در cache نگهداری می‌شوند.
- اگر اپ Force Stop شود، محدودیت‌های اندروید ممکن است دریافت اعلان را تا اجرای مجدد اپ متوقف کند.
- سرویس فقط ورود و خواندن API را انجام می‌دهد؛ هیچ درخواست نوشتنی به اسکریپت نمی‌فرستد.
- تا ثبت Secrets و تکمیل Firebase، اعلان فعال نخواهد شد.
