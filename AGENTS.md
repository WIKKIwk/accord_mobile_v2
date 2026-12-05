# Wikki’ning Mac’ida Accord Mobile V2 bilan ishlash

Faol repo `/Volumes/Samsung990P/Accord_project/accord_mobile_v2`. Tahrir, test va commitni shu yerda bajar. Ilovani SSD’dagi Flutter muhiti bilan ishga tushirish uchun `accord-ssd v2 make run` buyrug‘idan foydalan.

Ish papkasi va Git qoidalari [Accord loyihasining AGENTS.md faylida](../AGENTS.md) yozilgan.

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
