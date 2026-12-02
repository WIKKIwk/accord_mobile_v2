part of 'app_localizations.dart';

const _workerMaterialUseTranslations = {
  'worker.roll_meter.title': {'uz': 'Qatlam bo‘yicha rulon sarfi', 'en': 'Roll usage by layer', 'ru': 'Расход рулонов по слоям'},
  'worker.roll_meter.used': {'uz': 'Sarf', 'en': 'Used', 'ru': 'Расход'},
  'worker.roll_meter.total': {'uz': 'Jami', 'en': 'Total', 'ru': 'Итого'},
  'worker.roll_meter.checkpoint': {'uz': 'Joriy metrajni qayd etish', 'en': 'Record current counter', 'ru': 'Записать текущий счётчик'},
  'worker.roll_meter.film_kg': {'uz': 'Qayd etilgan metraj uchun hisobiy plyonka vazni', 'en': 'Estimated film weight for recorded meters', 'ru': 'Расчётная масса плёнки по учтённому метражу'},
  'worker.roll_meter.mix': {'uz': 'O‘lchangan material ulushlari bo‘yicha taxmin', 'en': 'Estimate from measured material proportions', 'ru': 'Расчёт по измеренным долям материалов'},
  'worker.roll_meter.per_1000': {'uz': '1 000 m tayyor mahsulot uchun', 'en': 'Per 1,000 m of finished product', 'ru': 'На 1 000 м готовой продукции'},
  'worker.roll_meter.net_m': {'uz': 'Buyurtma vazniga mos sof metraj', 'en': 'Net length for the order weight', 'ru': 'Чистый метраж на вес заказа'},
  'worker.roll_meter.production_m': {'uz': 'Chiqindi va yaxlitlash bilan metraj', 'en': 'Length including waste and rounding', 'ru': 'Метраж с учётом отходов и округления'},
  'worker.roll_meter.input': {'uz': 'Kirish ruloni metraji uchun tayyor mahsulot taxmini', 'en': 'Finished product estimate for input roll length', 'ru': 'Оценка готовой продукции на метраж входного рулона'},
  'worker.roll_meter.adhesive': {'uz': 'Kley', 'en': 'Adhesive', 'ru': 'Клей'},
  'worker.roll_meter.counter': {'uz': 'Uskuna hisoblagichi', 'en': 'Machine counter', 'ru': 'Счётчик машины'},
  'worker.roll_meter.layer': {'uz': 'Qatlam', 'en': 'Layer', 'ru': 'Слой'},
  'worker.roll_meter.mount': {'uz': 'Rulonni o‘rnatish', 'en': 'Mount roll', 'ru': 'Установить рулон'},
  'worker.roll_meter.mounted': {'uz': 'Ishlatilmoqda', 'en': 'In use', 'ru': 'В работе'},
  'worker.roll_meter.finish': {'uz': 'Rulon sarfini yakunlash', 'en': 'Finish roll usage', 'ru': 'Закончить учёт рулона'},
  'worker.roll_meter.empty': {'uz': 'Bu bosqichda muqobil qatlam uchun tayyor rulon yoki qayd etilgan sarf yo‘q.', 'en': 'No eligible rolls or recorded usage for this stage.', 'ru': 'Для данного этапа нет подходящих рулонов или записей расхода.'},
  'worker.roll_meter.reload': {'uz': 'Jurnalni qayta yuklash va yozuvni tekshirish', 'en': 'Reload and check the saved reading', 'ru': 'Обновить журнал и проверить запись'},
  'worker.roll_meter.close_required': {'uz': '«Qatlam bo‘yicha rulon sarfi»ni ochib, oxirgi hisoblagichni kiriting.', 'en': 'Open Roll usage by layer and enter the final counter.', 'ru': 'Откройте расход рулонов по слоям и введите конечное показание.'},
  'worker.material_use.setting': {
    'uz': 'Apparat egasi istalgan xomashyoni biriktirishi',
    'en': 'Operator may assign raw materials',
    'ru': 'Оператор может назначать сырьё',
  },
  'worker.material_use.setting_description': {
    'uz':
        'Apparat oldiga ko‘chirilgan, buyurtmaga mos bo‘sh xomashyoni tasdiqsiz ulab ishlatishga ruxsat beradi.',
    'en':
        'Allow the operator to use compatible, unassigned material delivered to this apparatus without approval.',
    'ru':
        'Разрешить использовать подходящее свободное сырьё у аппарата без согласования.',
  },
  'worker.material_use.button': {
    'uz': 'Xomashyo ulash',
    'en': 'Assign material',
    'ru': 'Назначить сырьё',
  },
  'worker.material_use.scan': {
    'uz': 'Apparat oldidagi mos xomashyo QRini skan qiling',
    'en': 'Scan compatible material at this apparatus',
    'ru': 'Сканируйте подходящее сырьё у аппарата',
  },
  'worker.material_use.confirm': {
    'uz': 'Ushbu xomashyoni buyurtma uchun sarflamoqchimisiz?',
    'en': 'Use this material for the order?',
    'ru': 'Использовать это сырьё для заказа?',
  },
  'worker.material_use.yes': {'uz': 'Ha', 'en': 'Yes', 'ru': 'Да'},
  'worker.material_use.no': {'uz': 'Yo‘q', 'en': 'No', 'ru': 'Нет'},
  'worker.material_use.accepted': {
    'uz': 'Mos xomashyo tasdiqlandi',
    'en': 'Compatible material confirmed',
    'ru': 'Подходящее сырьё подтверждено',
  },
  'worker.material_use.rejected': {
    'uz': 'Bu xomashyo ushbu buyurtma uchun mavjud mos ro‘yxatda yo‘q',
    'en':
        'This material is not in the available compatible list for this order',
    'ru': 'Сырьё отсутствует в списке доступного подходящего сырья для заказа',
  },
  'worker.material_use.failed': {
    'uz': 'Xomashyo holatini yangilab bo‘lmadi. Qayta urinib ko‘ring.',
    'en': 'Could not update material. Please try again.',
    'ru': 'Не удалось обновить сырьё. Повторите попытку.',
  },
};
