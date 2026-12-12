import 'dart:async';

import 'package:http/http.dart' as http;

import '../../../core/api/mobile_api.dart';

String openedOrderEditErrorReason(Object error) {
  if (error is TimeoutException) {
    return 'Serverdan javob kutish muddati tugadi. So‘rov serverga yetib '
        'borgan bo‘lishi mumkin; buyurtmani qayta ochib, o‘zgarish '
        'saqlanganini tekshiring.';
  }
  if (error is http.ClientException) {
    return 'Server bilan aloqa o‘rnatilmadi yoki uzildi. Internet va '
        'server manzilini tekshiring. Qayta saqlashdan oldin buyurtmani '
        'ochib, oxirgi holatini tekshiring.';
  }
  if (error is FormatException) {
    return 'Server javobi kutilgan ma’lumot formatida kelmadi. '
        'Buyurtmani qayta ochib holatini tekshiring; administrator '
        'server va ilova versiyalari mosligini tekshirishi kerak.';
  }
  if (error is! MobileApiException) {
    return 'Tahrirlash vaqtida kutilmagan xato yuz berdi. '
        'Buyurtmani qayta ochib holatini tekshiring. Muammo takrorlansa, '
        'mas’ul administratorga buyurtma raqamini yuboring.';
  }
  if (error.statusCode == 401) {
    return 'Kirish sessiyasi tugagan. Hisobingizga qayta kiring.';
  }
  if (error.statusCode == 403) {
    return 'Hisobingizda buyurtmani tahrirlash huquqi yo‘q. '
        'Mas’ul administratordan ruxsatlarni tekshirishni so‘rang.';
  }
  if (error.code.startsWith('order_edit_') &&
      error.message.trim().isNotEmpty &&
      !error.message.contains(RegExp(r'[<>]'))) {
    return error.message;
  }
  if (const {502, 503, 504}.contains(error.statusCode)) {
    return 'Serverga olib boruvchi xizmat javob ololmadi yoki server '
        'hozir ishlamayapti. Administrator server va ulanish xizmatini '
        'tekshirishi kerak. Buyurtmani qayta ochib, saqlangan holatini tekshiring.';
  }
  if ((error.statusCode ?? 0) >= 500) {
    return 'Server buyurtma ma’lumotlarini tekshira yoki saqlay olmadi. '
        'Bu kiritgan ma’lumotlaringizdagi xato emas. Buyurtmani qayta '
        'ochib holatini tekshiring; muammo takrorlansa, mas’ul '
        'administratorga buyurtma raqamini yuboring.';
  }
  // Also accept errors from older clients that wrapped the server reason
  // with an operation prefix and an HTTP suffix.
  final reason = error.message
      .replaceFirst(RegExp(r'^So‘ralgan amal bajarilmadi:\s*'), '')
      .replaceFirst(RegExp(r'\s*\(HTTP \d+\)$'), '')
      .trim();
  // Also explain the legacy server response during a rolling update.
  if (reason ==
      'Buyurtmaning asl Calculate ma’lumotlari saqlanmagan: tahrirlash mumkin emas') {
    return 'Bu buyurtmaning dastlabki Calculate hisob-kitobi bazada '
        'saqlanmagan va unga mos yagona shablon aniqlanmadi. Bu hozir '
        'kiritgan ma’lumotlaringizdagi xato emas. Hisob-kitobni taxmin '
        'qilib o‘zgartirmaslik uchun tahrirlash bloklandi. Mas’ul '
        'administratorga buyurtma raqamini yuboring.';
  }
  if (reason.isEmpty || reason == 'So‘ralgan amal bajarilmadi') {
    return 'Server tahrirlash so‘rovini bajarmadi, lekin sababini '
        'yubormadi. Mas’ul administratorga buyurtma raqamini yuboring.';
  }
  return reason;
}
