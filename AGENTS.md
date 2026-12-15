# Wikki’ning Mac’ida Accord Mobile V2 bilan ishlash

Faol repo `/Volumes/Samsung990P/Accord_project/accord_mobile_v2`. Tahrir, test va commitni shu yerda bajar. Ilovani SSD’dagi Flutter muhiti bilan ishga tushirish uchun `accord-ssd v2 make run` buyrug‘idan foydalan.

Ish boshida [Accord umumiy yo‘riqnomasini](/Volumes/Samsung990P/Accord_project/AGENTS.md) hali o‘qimagan bo‘lsang, o‘qi. Undagi MES, CodeGraph (`refresh`), Git va ishlayotgan xizmatlar qoidalariga amal qil.

Dart’da metod nomi takrorlansa, ta’rif fayli va tegishli sinf yoki `extension`ni tekshir. CodeGraph’da faylni `codegraph node -f <fayl> <metod>` bilan tanlash mumkin.

## V2’da kod yozishdan oldin

1. `pwd -P` va `git status --short --branch` bilan repo, joriy branch va avvalgi o‘zgarishlarni tekshir. Faqat so‘ralgan vazifani bajar.
2. UI, sahifa yoki biznes qoidasi kerak bo‘lsa, [komponentlar, sahifalar va logika katalogi](docs/reusable_components.md)dan vazifa bo‘yicha qidir. Rol nomi bilan cheklanma. Mavjud kodda konstruktorni, chaqiruvlarni va tegishli testni ko‘r. Masalan, `rg -n 'AppSearchField|PartyCreateScreen|compareSupplierItemsByName' lib/src test` bilan qidiruv maydoni, yaratish sahifasi va saralash qoidasini topasan.
3. Vazifa bir xil bo‘lsa, mavjud komponent yoki sahifani ishlat. Masalan, qidiruv uchun `AppSearchField`ga `onChanged` va `onClear` uzat. Mijoz va ta’minotchi uchun `PartyCreateScreen.customer` va `.supplier` bor. Farq faqat matn, ma’lumot yoki amalda bo‘lsa, uni parametr yoki callback bilan ber.
4. O‘xshash nusxalar uchrasa, ishlash tartibi, ruxsatlar, yuklanish, bo‘sh va xato holatlari hamda testlarini solishtir. Birlashtirish vazifaga kirsa, eng to‘liq va sinovdan o‘tgan variantni tanla. Chaqiruvchilarni ko‘chir, eski nomga murojaat qolmaganini tekshir, keyin nusxani olib tashla. Faqat ko‘rinishi o‘xshash oqimlarni majburan birlashtirma.

### Rol yoki biznes amali o‘zgarganda

- [MES qidiruv yo‘riqnomasi](../mini_rs_erp/docs/mes-lookup.md) orqali [BR indeksidan](../mini_rs_erp/docs/business-rules/INDEX.md) amalni top. Xodim yoki rol almashsa, mos CR ssenariysini tanla. Masalan, `python3 -B ../mini_rs_erp/docs/cross-role-regression/scripts/selection.py CR-REPAUSE-004 --repo V2` ko‘rsatgan Flutter testini bajar.
- Bir xil rol va amal uchun ekrandagi imkoniyatni ERP qarori bilan solishtir. Ruxsat o‘zgarsa, huquqi bor, huquqi olib tashlangan va keshda eski huquqi qolgan profillarni solishtir. Xodim almashsa, oldingi xodimning amali yangi akkauntdan yuborilmasligini tekshir. Umumiy sahifadan foydalanuvchi boshqa rolning ishlashi saqlansin.
- Navigatsiya o‘zgarsa, menyu, ichki sahifadan o‘tish va manzilni to‘g‘ridan to‘g‘ri ochishni alohida tekshir. Bosh sahifadan tugmani olib tashlash boshqa yo‘ldan ochiladigan sahifani avtomatik yopmasin. [Rol yo‘llari](lib/src/app/access/role_routes.dart), [sahifa huquqlari](lib/src/app/access/route_capabilities.dart) va [RouteAccess.allows](lib/src/app/access/route_access.dart) qarorini birga ko‘r.
- API yoki ruxsat o‘zgarsa, [ERP yo‘riqnomasini](../mini_rs_erp/AGENTS.md) hisobga olib, ikki tomondagi HTTP usuli, manzil, so‘rov va javobni solishtir. Mobil navigatsiya testi server ruxsatini tasdiqlamaydi. Asinxron yozuvda akkaunt yoki server almashishi, javob yo‘qolishi va takroriy yuborish oqibatini tekshir.
- Avval tegishli testni top, yetishmagan muhim holatni qo‘sh. Xato bo‘lsa, uni testda takrorla. Sababini tuzatib, shu testni va unga bog‘liq testlarni qayta bajar. Kutilgan natijani faqat yangi talab o‘zgartirgan joyda yangila.

| O‘zgargan amal | Tegishli Flutter testlari |
|---|---|
| Rol va sahifaga kirish | [Rezka master](test/rezka_master_role_test.dart), [rol chegaralari](test/route_access_test.dart), [sahifa huquqlari](test/app_route_capability_test.dart), [savdo menejeri](test/sales_manager_role_test.dart) |
| Startni bekor qilish va pauza | [Ijrochi almashuvi](test/cross_role/start_pause_test.dart), [Cancel Start](test/cancel_start_api_test.dart), [vaqtinchalik pauza](test/temporary_pause_api_test.dart) |
| Resume va qayta pauza | [Joriy ijrochi va sessiya](test/cross_role/resume_test.dart), [API](test/resume_re_pause_api_test.dart) |
| Ishni qayta ochish yoki yopish | [Ijrochi va qarorlar](test/cross_role/completion_test.dart), [qayta ochish](test/work_reactivation_api_test.dart), [qayta yopish](test/work_reactivation_reclose_api_test.dart) |
| Tayyorlov jurnali | [Jurnal](test/preparation_production_journal_test.dart) |

Faqat tegishli testlarni tanla. Masalan, Rezka master navigatsiyasi uchun `accord-ssd v2 flutter test --no-pub test/rezka_master_role_test.dart test/route_access_test.dart test/app_route_capability_test.dart`. Umumiy qoida o‘zgarsa, unga bog‘liq rollarda ham faqat so‘ralgan farqlar qolganini tekshir.

### Nomlash va joylashtirish

| Mas’uliyat | `lib/src/` ichidagi joyi |
| --- | --- |
| Domen qoidalariga bog‘lanmagan UI | `core/widgets/` ichida vazifasiga mos papka, masalan `forms/` yoki `pickers/` |
| Bir nechta modulga kerak bo‘lgan biznes UI | `features/shared/presentation/` va uning `widgets/` papkasi |
| Bir modulga tegishli sahifa va komponentlar | `features/<modul>/presentation/` va `presentation/widgets/` |
| Hisoblash, saralash va tekshiruv | Modulning `logic/` papkasi. Faqat rolga xos farq uchun `logic/<rol>/`, masalan `management/logic/sales_manager/home_actions.dart` |
| So‘rovlar, holat va modellar | Modulning `data/`, `state/`, `models/` papkalari. Mavjud repozitoriy va keshni qayta ishlat |

Umumiy nom vazifani ifodalasin. Dart fayllari uchun `snake_case`, sinflar uchun `UpperCamelCase`, funksiya va maydonlar uchun `lowerCamelCase` ishlat. Yangi umumiy komponent yoki sahifa qo‘shilsa, katalogga vazifasi va fayl havolasini kirit.

Biznes qoidalariga `BuildContext` yoki ekran importini kiritma. Navigatsiyada `AppRoutes` va `RouteAccess.canOpen`ni ishlat. `await`dan so‘ng UI’ga murojaatdan oldin `State` uchun `mounted`, parametr orqali kelgan kontekst uchun `context.mounted`ni tekshir. Sessiya, faol sahifa va amal ruxsati tekshiruvlarini saqla.

Material va Cupertino uchun `package:material_ui/material_ui.dart` va `package:cupertino_ui/cupertino_ui.dart`ni ishlat. Tarjima delegatlarini [app.dart](lib/src/app/app.dart)dagi namunaga mosla. `part of` fayliga kerakli importni asosiy kutubxonaga qo‘sh.

### O‘zgarishni tekshirish va saqlash

- Avval o‘zgargan xatti-harakatga mos testni bajar. Masalan, `accord-ssd v2 flutter test --no-pub test/party_create_screen_test.dart`. Xatoni tuzatganda uni takrorlaydigan test qo‘sh. Umumiy komponent o‘zgarsa, unga bog‘liq sahifalarni ham tekshir.
- UI o‘zgarsa, `accord-ssd v2 make check-ui-reuse UI_REUSE_FLAGS=--show-inline` va `accord-ssd v2 flutter test --no-pub test/reusable_components_architecture_test.dart`ni bajar. Skaner turlicha yozilgan bir xil vazifani o‘tkazib yuborishi mumkin. Rol yoki marshrut o‘zgarsa, `test/route_access_test.dart` va `test/app_route_capability_test.dart`ni ham sinovdan o‘tkaz.
- Kod uchun `accord-ssd v2 flutter analyze --no-pub --fatal-infos --fatal-warnings`ni bajar. Maqsad — 0 error, 0 warning, 0 info. Muammoni manbasida tuzat. Qoidani o‘chirish, `ignore` qo‘shish yoki faylni tahlildan chiqarish bilan natijani yashirma.
- Keng ta’sirli o‘zgarishda `accord-ssd v2 make test` asosiy to‘plam va production manzili testlarini bajaradi. Brauzer testlari alohida ishlaydi. PostgreSQL E2E uchun ajratilgan vaqtinchalik muhit kerak. O‘tkazib yuborilgan sinovlarni hisobotda alohida ko‘rsat.
- Har bir tugallangan va tekshirilgan o‘zgarishni joriy branchda alohida commit qil. Faqat o‘zing o‘zgartirgan qismlarni tanla. `git diff --cached --check` va `git diff --cached` bilan tarkibni ko‘r. Foydalanuvchi o‘zgarishlarini saqla. Yangi branch yoki worktree uchun aniq ruxsat kerak.

## Mac’dagi sessiyalar uchun ruxsat

Mac’dagi sessiyani, jumladan fon sessiyasini, ochish, qayta ishga tushirish yoki to‘xtatishdan oldin foydalanuvchidan aynan shu amalga aniq ruxsat ol. Bu `make run`, `flutter run`, `screen` va lokal xizmatlarga ham tegishli. Kodni o‘zgartirish, test qilish yoki serverni tekshirish so‘rovi bunday ruxsat bermaydi. Brauzer tabini ochish yoki yangilash uchun ham aniq ruxsat ol.

## iOS signing va OTA eksporti

Xcode 27 beta Mac qulflanganda Keychain’dan hisobni o‘qiy olmay, Xcode hisoblar ro‘yxatini bo‘shatishi mumkin. Signing qiladigan build, archive yoki IPA eksporti buyrug‘ini `./tools/runtime/with_unlocked_mac_for_signing.sh <buyruq> [argumentlar...]` orqali ishga tushir. Bu `-allowProvisioningUpdates` va `xcodebuild -exportArchive` buyruqlariga ham tegishli. Skript Mac qulflanganida signingni boshlamaydi. Ochiq bo‘lsa, buyruq tugaguncha ekranni uyg‘oq ushlab turadi. `make ios-release-install` shu skriptni build bosqichida ishlatadi. Faqat tayyor ilovani `devicectl` bilan o‘rnatishda bu tekshiruv kerak bo‘lmaydi.

## Yangi iPhone imzolash profilida yo‘q bo‘lsa

`0xe8008012` yoki `Provisioning profile doesn't include the currently selected device` chiqsa, Apple Developer saytiga qayta login so‘rashdan oldin Xcode’dagi mavjud paid Team sessiyasini ishlat. 2026-12-03 kuni Dostonning iPhone 15 Pro Max’i shu yo‘l bilan ro‘yxatdan o‘tdi.

1. `xcrun devicectl` bilan kerakli iPhone’ning UDID’sini, USB ulanishini, pairing va Developer Mode holatini tekshir. Xcode loyiha sozlamalaridan bundle ID va paid Team’ni o‘qi. O‘sha safar Team `G7WM6NZVD5` ishlatilgan.
2. Automatic Signing orqali aynan shu qurilma uchun profil so‘rashda `xcodebuild` buyrug‘ida `-configuration Release -sdk iphoneos -destination "platform=iOS,id=<UDID>" -allowProvisioningUpdates -allowProvisioningDeviceRegistration` ishlat. Swift Package Manager’ni saqla. Xcode 27 beta 3 `-dry-run` ni qo‘llamadi.
3. Yangilangan Apple Development profilining `ProvisionedDevices` ro‘yxatida UDID borligini `security cms -D -i <profile>` bilan tasdiqla. Tayyor Release `.xcarchive` bo‘lsa, uni `xcodebuild -exportArchive` orqali `method=debugging`, `signingStyle=automatic`, `destination=export` va loyiha paid Team’i bilan qayta eksport qil. `debugging` eksport usulining nomi. App avvalgi Release build’dan olinadi.
4. Eksport qilingan `.ipa` ichidagi `Payload/Runner.app` imzosi, profilidagi UDID, bundle ID va so‘ralgan API manzilini tekshir. `xcrun devicectl device install app --device <UDID> <Runner.app>` bilan ustidan o‘rnat va natijani tasdiqla. USB uchun yangilangan Development profil mavjud OTA build’ning Ad Hoc ro‘yxatini o‘zgartirmaydi.
