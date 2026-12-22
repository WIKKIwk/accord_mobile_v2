part of 'app_localizations.dart';

extension ProductionReportLabels on AppLocalizations {
  String get reportTitle => _t('Hisobot', 'Report', 'Отчёт', 'رپورٹ');
  String reportSelected(int count) => _t('$count ta tanlandi',
      '$count selected', 'Выбрано: $count', '$count منتخب کیے گئے');
  String reportText(String key) => switch (key) {
        'preparing' => _t('Fayl tayyorlanmoqda…', 'Preparing file…',
            'Подготовка файла…', 'فائل تیار ہو رہی ہے…'),
        'busy' => _t('Server band. Birozdan so‘ng qayta urining.', 'Server busy. Try again shortly.', 'Сервер занят. Повторите чуть позже.', 'سرور مصروف ہے۔ تھوڑی دیر بعد دوبارہ کوشش کریں۔'),
        'expired' => _t('Fayl muddati tugadi. Hisobotni qayta tayyorlang.', 'File expired. Generate the report again.', 'Срок хранения истёк. Создайте отчёт снова.', 'فائل کی میعاد ختم ہوگئی۔ رپورٹ دوبارہ بنائیں۔'),
        'general' => _t('Umumiy hisobot', 'Combined report', 'Сводный отчёт',
            'مشترکہ رپورٹ'),
        'workersZip' => _t('Ishchilar bo‘yicha ZIP', 'Individual reports ZIP',
            'Архив по сотрудникам', 'کارکنوں کی الگ رپورٹس'),
        'noData' => _t(
            'Tanlangan davr va filtrlar bo‘yicha ma’lumot yo‘q',
            'No data for this period and filters',
            'Нет данных за период с этими фильтрами',
            'منتخب مدت اور فلٹرز کے لیے کوئی ڈیٹا نہیں'),
        'exportError' => _t(
            'Hisobotni tayyorlab bo‘lmadi. Davrni tekshirib, qayta urining.',
            'Report failed. Check the dates and retry.',
            'Не удалось создать отчёт. Проверьте даты и повторите.',
            'رپورٹ تیار نہیں ہوئی۔ تاریخیں چیک کریں اور دوبارہ کوشش کریں۔'),
        'saveError' => _t('Faylni saqlab bo‘lmadi', 'Could not save file',
            'Не удалось сохранить файл', 'فائل محفوظ نہیں ہو سکی'),
        'filter' => _t('Filtr', 'Filter', 'Фильтр', 'فلٹر'),
        'today' => _t('Bugun', 'Today', 'Сегодня', 'آج'),
        'yesterday' => _t('Kecha', 'Yesterday', 'Вчера', 'کل'),
        'day' =>
          _t('Kun tanlash', 'Choose day', 'Выбрать день', 'دن منتخب کریں'),
        'month' =>
          _t('Oy tanlash', 'Choose month', 'Выбрать месяц', 'مہینہ منتخب کریں'),
        'range' => _t('Sana oralig‘i', 'Date range', 'Период', 'تاریخ کی حد'),
        'all' => _t('Barchasi', 'All', 'Все', 'سب'),
        'process' => _t('Jarayon', 'Process', 'Процесс', 'عمل'),
        'pechat' => _t('Bosma', 'Printing', 'Печать', 'پرنٹنگ'),
        'machine' => _t('Apparat', 'Machine', 'Аппарат', 'مشین'),
        'worker' => _t('Ishchi', 'Worker', 'Работник', 'کارکن'),
        'status' => _t('Holat', 'Status', 'Статус', 'حالت'),
        'pending' =>
          _t('Boshlanmagan', 'Not started', 'Не начато', 'شروع نہیں ہوا'),
        'running' => _t('Ishlayotgan', 'In progress', 'В работе', 'جاری ہے'),
        'paused' => stageParticipantsText('paused'),
        'frozen' => _t('Muzlatilgan', 'Frozen', 'Заморожено', 'منجمد'),
        'completed' => _t('Tugallangan', 'Completed', 'Завершено', 'مکمل'),
        'and' => _t('VA', 'AND', 'И', 'اور'),
        'add' => _t('Qo‘shimcha shart', 'Add condition', 'Добавить условие',
            'شرط شامل کریں'),
        'apply' => _t('Qo‘llash', 'Apply', 'Применить', 'لاگو کریں'),
        'search' => _t('Qidirish', 'Search', 'Поиск', 'تلاش'),
        'empty' =>
          _t('Topilmadi', 'No matches', 'Ничего не найдено', 'کچھ نہیں ملا'),
        'error' => _t('Ro‘yxatni yuklab bo‘lmadi', 'Could not load list',
            'Не удалось загрузить список', 'فہرست لوڈ نہیں ہو سکی'),
        _ => adminText('apparatus.option.$key'),
      };
}
