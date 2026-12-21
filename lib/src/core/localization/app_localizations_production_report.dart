part of 'app_localizations.dart';

extension ProductionReportLabels on AppLocalizations {
  String get reportTitle => _t('Hisobot', 'Report', 'Отчёт', 'رپورٹ');
  String reportSelected(int count) => _t('$count ta tanlandi',
      '$count selected', 'Выбрано: $count', '$count منتخب کیے گئے');
  String get reportExportUnavailable => _t(
      'Faylni yuklab olish hozircha mavjud emas',
      'File download is not available yet',
      'Скачивание файла пока недоступно',
      'فائل ڈاؤن لوڈ ابھی دستیاب نہیں ہے');

  String reportText(String key) => switch (key) {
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
