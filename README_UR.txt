زین ڈیلیوری اسٹور — ایک مرتبہ سیٹ اپ

آپ کے Supabase Project URL اور publishable key پہلے سے ویب سائٹ میں شامل ہیں۔
اس فائل میں index.html اور setup.sql موجود ہیں۔

صرف ایک مرتبہ یہ کام کریں:
1) Supabase Dashboard کھولیں، اپنا موجودہ پروجیکٹ منتخب کریں۔
2) SQL Editor > New query کھولیں۔
3) setup.sql کا پورا متن پیسٹ کریں اور Run دبائیں۔
4) Authentication > Users > Add user سے اپنا ایڈمن ای میل/پاس ورڈ بنائیں۔
5) اس صارف کی UUID کاپی کریں۔ SQL Editor میں یہ چلائیں، UUID اپنی اصل UUID سے بدلیں:
   insert into public.admin_users(user_id) values ('اپنی-UUID-یہاں');
6) index.html فائل Netlify پر deploy کریں (یا ZIP کو extract کرکے فولڈر deploy کریں)۔

اس کے بعد ویب سائٹ اور Supabase کا کنکشن برقرار رہے گا؛ بار بار API URL یا key ڈالنے کی ضرورت نہیں۔
اہم: ایڈمن پاس ورڈ ChatGPT میں نہ بھیجیں۔ صرف Supabase میں بنائیں۔
Publishable key براؤزر میں استعمال کے لیے ہے؛ service_role/secret key کبھی ویب سائٹ میں نہ ڈالیں۔

نوٹ: یہ ابتدائی قابلِ استعمال اسٹور ہے۔ ادائیگی، ڈیلیوری فیس، اسٹاک/quantity، OTP اور خودکار WhatsApp نوٹیفکیشن ابھی شامل نہیں۔
