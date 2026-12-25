# Accord Mobile V2’da umumiy komponentlarni topish

Avval vazifa bo‘yicha nomni qidiring. Masalan, «Brigader sahifasida kunlik jami uchun `SummaryCard` ishlat» yoki «Buyurtmani tanlashda `M3AsyncPickerSheet` ishlat». Rol sahifaning kontekstini bildiradi. Komponentning nomi uning vazifasini bildiradi.

## Bir nechta modulda ishlatiladigan UI

| Vazifa | Import uchun fayl |
| --- | --- |
| Admin va tayyorlov masterida apparat uchun ketma-ket yoki erkin rejim | [ApparatusQueuePolicyTile](../lib/src/features/admin/presentation/admin_queue_policy_screen.dart) |
| Home sahifasidagi tezkor yo‘l kartasi | [HomeShortcutCard](../lib/src/core/widgets/cards/home_shortcut_card.dart) admin va tayyorlov masteri uchun bir xil ko‘rinish va o‘lcham beradi. |
| Jami yoki asosiy ko‘rsatkich | [SummaryCard](../lib/src/core/widgets/cards/summary_card.dart) |
| Katalog qatori | [CatalogListRow](../lib/src/core/widgets/lists/catalog_list_row.dart) |
| Matn bo‘yicha qidirish | [AppSearchField](../lib/src/core/widgets/forms/app_search_field.dart) uchun `pageTitle` berilsa, bo‘sh qidiruv o‘rnida sahifa nomi va qidirish tugmasi ko‘rinadi. |
| Filtrni ochish va tanlash | [ExpandableFilterChip](../lib/src/core/widgets/filters/expandable_filter_chip.dart) bitta qiymatni yoki `selectedValues` orqali bir necha qiymatni belgilaydi. |
| Telefon raqamini kiritish | [InlinePhoneField](../lib/src/core/widgets/forms/inline_phone_field.dart) |
| Mahalliy ro‘yxat yoki serverdan tanlash | [M3PickerSheet va M3AsyncPickerSheet](../lib/src/core/widgets/pickers/m3_picker_sheet.dart) |
| Ortga qaytish tugmasi | [NativeBackButtonSlot](../lib/src/core/widgets/navigation/native_back_button.dart) — AppShell, AppBar, qidiruv maydoni va ichki sarlavhalar uchun. |
| Bo‘limlar orasida o‘tish | [SurfaceTabBar](../lib/src/core/widgets/navigation/surface_tab_bar.dart) |
| Amallar menyusi | [FabActionMenu va FabOverlayActionMenu](../lib/src/core/widgets/navigation/fab_action_menu.dart) |
| Yuqorida xabar ko‘rsatish | [showTopNotice](../lib/src/core/widgets/feedback/top_notice.dart) |
| Buyurtma rasmi | [OrderImageThumb va OrderCoverImage](../lib/src/features/shared/presentation/widgets/order_image_thumb.dart) |
| Skaner holati va chirog‘i | [ScanStatusPill](../lib/src/core/widgets/scanner/scan_status_pill.dart) va [ScannerTorchButton](../lib/src/core/widgets/scanner/scanner_torch_button.dart) |

## Bir nechta rol ishlatadigan sahifalar

| Vazifa | Sahifa yoki komponent |
| --- | --- |
| Bosh menyu va jo‘natmalar tarixi | [ManagementHomeScreen](../lib/src/features/management/presentation/management_home_screen.dart) va [DispatchActivityScreen](../lib/src/features/management/presentation/dispatch_activity_screen.dart) |
| Ishchining kunlik ishi | [WorkerDailyWorkScreen](../lib/src/features/shared/presentation/worker_daily_work_screen.dart) Toshkent vaqti bo‘yicha aparatchining WIP’lari, rezka masteri jamoasi yoki tayyorlov ishchisining o‘z apparatida tugatgan bichimlari va rulon bo‘lish natijalarini ko‘rsatadi. |
| Ishchi navbati sahifasi | [ProductionQueuePage va WorkerQueueTabs](../lib/src/features/production/presentation/widgets/production_queue_page.dart) apparatchi, Metalayzer va [tayyorlov rezkasi](../lib/src/features/raw_material_split/presentation/raw_split_worker_queue.dart) uchun umumiy qidiruv, menyu, navigatsiya va varaqlar. |
| Ishlab chiqarish navbatlari | [ProductionOrdersScreen](../lib/src/features/production/presentation/orders/production_orders_screen.dart) uchun `.workerQueue`, `.supplySequence`, `.qolipTasks` yoki `.materialTasks` |
| Ochiq buyurtmalar ro‘yxati va boshlang‘ich WIP | [OpenedOrderList](../lib/src/features/production/presentation/widgets/opened_order_list.dart) bitta tanlov uchun `selectedOrderId`, hisobotdagi ko‘p tanlov uchun `selectedOrderIds`ni oladi. Boshlang‘ich WIP uchun [OpeningWipScreen](../lib/src/features/production/presentation/opening_wip/opening_wip_screen.dart) |
| Buyurtma hisobi va texnologik xarita | [OrderCalculatorScreen](../lib/src/features/production/presentation/calculator/order_calculator_screen.dart) va [ProductionMapEditorScreen](../lib/src/features/production/presentation/map_editor/production_map_editor_screen.dart) |
| QR va paddon tafsilotlari | [ProgressQrScanScreen](../lib/src/features/production/presentation/progress_qr/progress_qr_scan_screen.dart) va [PaddonDetailScreen](../lib/src/features/paddons/presentation/detail/paddon_detail_screen.dart) |
| Katalog va mahsulot qo‘shish | [ItemCatalogScreen](../lib/src/features/catalog/presentation/item_catalog_screen.dart), [ItemCatalogList](../lib/src/features/catalog/presentation/widgets/item_catalog_list.dart) va [ItemCreationForm](../lib/src/features/catalog/presentation/widgets/item_creation_form.dart) |
| Foydalanuvchilar | [UserDirectoryScreen](../lib/src/features/directory/presentation/users/user_directory_screen.dart) va [UserCreateScreen](../lib/src/features/directory/presentation/create/user_create_screen.dart) |
| Mijoz yoki ta’minotchi yaratish | [PartyCreateScreen](../lib/src/features/directory/presentation/create/party_create_screen.dart) uchun `.customer` yoki `.supplier` |
| Mijoz yoki xomashyo ta’minotchisi tafsilotlari | [PartyDetailScreen](../lib/src/features/directory/presentation/party/party_detail_screen.dart) uchun `.customer` yoki `.materialSupplier` |
| Xomashyo biriktirish | [RawMaterialAssignmentPanel](../lib/src/features/raw_materials/presentation/assignment/raw_material_assignment_panel.dart) va [RawMaterialSettingsScreen](../lib/src/features/raw_materials/presentation/settings/raw_material_settings_screen.dart) |

## Takror yozishdan oldin

Mavjud komponentni topgach, chaqiruvlarini ham ko‘ring. Masalan, `rg -n 'DetailInfoRow|AssetDetailRow|GroupedInfoRow' lib/src` uchta turdagi qiymat qatorini ko‘rsatadi. Matn uzunligi, bo‘sh qiymat, katta shrift, bosish sohasi va o‘chirilgan holatni solishtiring. Bir xil vazifa boshqa rolda ham uchrasa, mavjud komponentning mos konstruktoridan foydalaning.

### Ma’lumot va profil

| Vazifa | Komponent va tanlash mezoni |
| --- | --- |
| Nom va qiymatni ixcham chiqarish | [DetailInfoRow](../lib/src/core/widgets/display/detail_info_row.dart) ixcham ko‘rinish, `.plain` oddiy matn, `.emphasized` qalin qiymat uchun ishlatiladi. `.plain` bo‘sh qiymatga chiziq qo‘yadi. |
| Ombordagi xususiyatni ikonka bilan chiqarish | [AssetDetailRow](../lib/src/core/widgets/display/asset_detail_row.dart) qiymatni o‘ngga tekislaydi. Katta shrift tanlanganda qiymat keyingi qatorga o‘tishi mumkin. |
| Bir guruhdagi birinchi va oxirgi qator | [GroupedInfoRow](../lib/src/core/widgets/display/grouped_info_row.dart) qatorning guruhdagi joyiga qarab burchaklarni yumaloqlaydi. |
| Son yoki holat | [LabeledMetric](../lib/src/core/widgets/display/labeled_metric.dart) nom va qiymatni, [AppStatusChip](../lib/src/core/widgets/display/app_status_chip.dart) holat matnini ko‘rsatadi. WIP uchun [WipStatusChip](../lib/src/features/shared/presentation/widgets/wip_status_chip.dart) va [WipBatchStatus](../lib/src/features/shared/models/wip_batch_status.dart) bor. |
| Belgili kvadrat | [SquareIconBadge](../lib/src/core/widgets/display/square_icon_badge.dart) qator uchun 30, `.large` tafsilot uchun 36 piksel joy oladi. |
| Profil qopqog‘i va amallar | [ProfileHeaderLayout](../lib/src/features/shared/presentation/widgets/profile_header.dart) avatar, fon yoki amal tugmasini almashtirish uchun ishlatiladi. [ProfileControlsToggle](../lib/src/features/shared/presentation/widgets/profile_controls_toggle.dart) ochilish holatini tashqaridan oladi. |
| Profil va kirish kodi | [ProfileHeader](../lib/src/features/shared/presentation/widgets/profile_header.dart), [InitialAvatar](../lib/src/core/widgets/display/initial_avatar.dart) va [AccessCodeField](../lib/src/features/shared/presentation/widgets/access_code_field.dart). Kodni ko‘rsatish yoki yangilash ruxsatini sahifa tekshiradi. |
| Foydalanuvchi sozlamalari | [PreferenceRow](../lib/src/core/widgets/lists/preference_row.dart) boshqaruv elementini, `.choice` tanlangan qiymatni qabul qiladi. [PreferenceOption](../lib/src/core/widgets/lists/preference_option.dart) til yoki rang tanlash oynasida ishlaydi. |
| Saqlanadigan sozlamalar | [SwitchSettingsCard](../lib/src/core/widgets/cards/switch_settings_card.dart) bir nechta tugma, yuklanish va qayta urinishni ko‘rsatadi. Qiymatlarni serverdan olish va saqlash sahifada qoladi. |

### Ro‘yxat, panel va forma

| Vazifa | Komponent va tanlash mezoni |
| --- | --- |
| Yonma-yon joylashgan ro‘yxat qatorlari | [M3SegmentedListGeometry.groupedRowRadius](../lib/src/core/widgets/lists/m3_segmented_list.dart) tutash qirralarni tekis qoldiradi. [RowText](../lib/src/core/widgets/lists/row_text.dart) sarlavha va izohni chiqaradi. |
| Bo‘sh ro‘yxatni qayta yuklash | [RefreshableRetryList](../lib/src/core/widgets/lists/refreshable_retry_list.dart) tugma va pastga tortish uchun bitta qayta yuklash funksiyasini chaqiradi. |
| Oynani yopish | [DialogTitleRow](../lib/src/core/widgets/feedback/dialog_title_row.dart) sarlavha va yopish tugmasini chiqaradi. Saqlash paytida tugmani o‘chirish uchun `onClose: null` bering. |
| Qidirib, tanlab, keyin tasdiqlash | [SearchableSelectionSheet](../lib/src/core/widgets/pickers/searchable_selection_sheet.dart) mahalliy ro‘yxatni filtrlaydi. Tanlangan qiymatlar va tasdiqlash tugmasini chaqiruvchi boshqaradi. |
| Tanlovni o‘chirish | [ClearablePickerField](../lib/src/core/widgets/forms/clearable_picker_field.dart) tanlash oynasini ochadi. `onClear` berilganda tozalash tugmasi ham ko‘rinadi. |
| Ixcham amal tugmasi | [appCompactActionButtonStyle](../lib/src/core/widgets/buttons/app_action_button_styles.dart) sana va QR kabi sarlavha amallariga mos. |
| Rezka usulini tanlash | [chooseRezkaPlan va RezkaModeOptions](../lib/src/features/preparation/presentation/widgets/rezka_mode_options.dart) master jurnalida va Ketma-ketlikdagi pauza qatorida server ruxsat bergan kesimlarni ko‘rsatadi. Pauzada qoldiqning usuli tanlanadi. [Ishchi QR oynasi](../lib/src/features/raw_material_split/presentation/raw_material_split_screen.dart) shu usullarning nomlarini `rezkaModeLabel` orqali oladi. Master usulni belgilaganida ishchi kesish usulini o‘zgartira olmaydi. |
| Tayyorlov va Director bo‘limining bosh sahifasi | [PreparationHomeCards](../lib/src/features/preparation/presentation/preparation_screen.dart) tayyorlov kartalarini bir xil tartibda chiqaradi. Director bo‘limida sakkizta yo‘l ochiladi. [Director bo‘limi](../lib/src/features/management/presentation/director_section_home.dart) tanlangan master huquqlarini faqat modul ochiq paytda ishlatadi. |
| Director bo‘limlari | [DirectorMenu](../lib/src/features/management/presentation/director_menu.dart) va [bo‘lim sozlamalari](../lib/src/features/management/presentation/production_section_editor.dart) master va xomashyoni M3PickerSheet orqali tanlaydi. PreparationApparatusWorkersScreen uchun DirectorSettingsTarget bo‘lim va master identifikatorlarini birga uzatadi. [DirectorDock](../lib/src/features/management/presentation/widgets/director_dock.dart) Director’ning barcha sahifalari va qayta ishlatilgan ish maydonlarida yagona pastki navigatsiyani ko‘rsatib, asl rollarning dock’lariga ta’sir qilmaydi. |
| Tayyorlov apparatlari va qo‘shimcha sozlamalar | [PreparationApparatusWorkersScreen](../lib/src/features/preparation/presentation/preparation_apparatus_workers_screen.dart) apparatlar ro‘yxatidan har birining sozlamalarini ochadi. Asosiy tayyorlovdagi mikron jadvalini [CuttingRollPlan](../lib/src/features/preparation/logic/preparation_cutting.dart) bichim va ishchi hisobotida bitta keng rulon uchun qo‘llaydi. `additional: true` bilan ishchi talabi, rezka va CPP kalitlarini ko‘rsatadi. [PreparationRezkaMachine](../lib/src/features/preparation/models/preparation_models.dart) apparat IDsi, turi va nomini ishchi tanlovida ham ishlatadi. |
| Ishlab chiqarish hisoboti | [ProductionReportScreen](../lib/src/features/management/presentation/production_report_screen.dart) admin va brigader uchun umumiy «Buyurtmalar» sahifasi. [ReportPeriodPicker](../lib/src/features/management/presentation/widgets/report_period_picker.dart) kun, oy yoki sana oralig‘ini tanlaydi. [ReportFilterSheet](../lib/src/features/management/presentation/widgets/report_filter_sheet.dart) jarayon, apparat, ishchi va holat shartlarini «VA» bilan bog‘laydi. [MobileProductionReport](../lib/src/core/api/admin/mobile_api_production_report.dart) filtrga mos buyurtma IDlarini oladi va ERP tayyorlagan Excel, CSV, PDF hamda ZIP fayllarini yuklaydi. |
| Tayyorlov rezka navbati | [Ishlab chiqarish navbati](../lib/src/features/preparation/presentation/preparation_work_map_screen.dart) apparatni adminning `SequenceApparatusFilter` filtri bilan tanlaydi. [Rezka navbati](../lib/src/features/preparation/presentation/preparation_rezka_sequence.dart) va ishchi [RawSplitSequenceRow](../lib/src/features/raw_material_split/presentation/raw_split_worker_queue.dart) qatorini birga ishlatadi. Sudrash uchun `M3SequenceList` va `M3SequenceDragHandle`, yangilanishlar uchun `WorkerListSync` ishlatiladi. |
| Bichim sxemasi va buyurtmalar | [PreparationCutStrip, PreparationCutTable va PreparationOverrunNote](../lib/src/features/preparation/presentation/widgets/preparation_cut_layout.dart) master va ishchi uchun kadrlarni, metrajni va astatkani ko‘rsatadi. Lineykadagi `onHadavoy` bo‘sh joy uchun `null`, mavjud kadr uchun variant indeksini [hadavoy oynasiga](../lib/src/features/production/presentation/orders/preparation/hadavoy_sheet.dart) uzatadi. [RawSplitCutPlan](../lib/src/features/raw_material_split/presentation/raw_split_cut_plan_card.dart) katta va kichik rezkada qolgan kadrlarning astatkasini shu komponent bilan ajratadi. [PreparationCuttingOrderPicker](../lib/src/features/preparation/presentation/widgets/preparation_cutting_order_picker.dart) rulon va alohida astatka uchun buyurtma tanlaydi. [Kadrlar paneli](../lib/src/features/production/presentation/orders/preparation/manual_cut_panel.dart) buyurtma eni, tanlangan kadrlar va apparat chegarasini ko‘rsatadi. [CutLaneDividers](../lib/src/features/shared/presentation/widgets/cut_lane_dividers.dart) bir buyurtma yoki rulon ichidagi kadrlarni rezka sxemasida ham ajratadi. |
| Tayyorlovda boshlang‘ich rulon kirimi | [PreparationOpeningWipScreen](../lib/src/features/preparation/presentation/preparation_opening_wip_screen.dart) faol va yopilgan buyurtmaga rulon kiritish, QR chop etish va ishlatilmagan kirimni bekor qilish. |
| Tayyorlov bichim qatori | [PreparationCuttingJobRow](../lib/src/features/preparation/presentation/widgets/preparation_cutting_job_row.dart) tayyorlov masterining ish xaritasi va tayyorlov ishchisi navbatida rulon qatorini bir xil ko‘rsatadi (`cuttingJobTitle` sarlavhasi, fon rangi va `preparationCuttingWorkMapSubtitle` bilan). |
| Rezka ishchisi | [workerRollActions va workerResumeAction](../lib/src/core/widgets/feedback/worker_order_detail_sheet.dart) yechish, davom ettirish va tugatish tugmalarini beradi. [workerRezkaFrameFields](../lib/src/core/widgets/forms/worker_rezka_fields.dart) metraj, vazn, babina va diametrni kiritish uchun ishlatiladi. |
| Ishchi buyurtmasi yoki rulon tafsilotlari | [showWorkerOrderDetailSheet, WorkerOrderDetailList, WorkerOrderDetailHeader va WorkerOrderDetailCard](../lib/src/core/widgets/feedback/worker_order_detail_sheet.dart) oynani, sarlavhani, yopish tugmasini va kartalarni bir xil ko‘rsatadi. |
| Tafsilot oynasi | [DetailSheet va DetailSheetHeader](../lib/src/core/widgets/feedback/detail_sheet.dart). `DetailSheet` ichida tutqich bor. Alohida oynalar uchun [AppSheetHandle](../lib/src/core/widgets/feedback/app_sheet_handle.dart) ishlatiladi. To‘g‘ri burchakli tutqich uchun `cornerRadius: 0` bering. |
| Ochiladigan karta | [ExpandableSummaryCard](../lib/src/core/widgets/lists/expandable_summary_card.dart) tafsilotni ochilganda quradi. Faqat sarlavha kerak bo‘lsa [ExpandableSectionHeader](../lib/src/core/widgets/lists/expandable_section_header.dart) ishlatiladi. |
| Menyu va tarix | [MenuActionRow](../lib/src/core/widgets/lists/menu_action_row.dart) va `.withSubtitle` menyu uchun. [HistoryEventRow](../lib/src/core/widgets/lists/history_event_row.dart) hodisa, sana va tafsilot uchun. |
| Qidiruv va tanlov | [InlineSearchBar](../lib/src/core/widgets/forms/inline_search_bar.dart) ro‘yxat ichidagi qidiruv uchun. Orqaga qaytish va tozalash kerak bo‘lsa [AppSearchField](../lib/src/core/widgets/forms/app_search_field.dart) ishlatiladi. [IconPickerField](../lib/src/core/widgets/forms/icon_picker_field.dart) bosilganda sahifa bergan tanlovni ochadi. |
| Tugmalar | [RoundedTapArea](../lib/src/core/widgets/buttons/rounded_tap_area.dart) yumaloq bosish sohasi, [SwitcherAddButton](../lib/src/core/widgets/buttons/switcher_add_button.dart) hisob yoki server qo‘shish uchun. [AppDialogActionRow.destructive](../lib/src/core/widgets/feedback/app_dialog_action_row.dart) bekor qilish tugmasini birinchi ko‘rsatadi. |
| Ro‘yxat holatlari | [EmptyListCard](../lib/src/core/widgets/lists/empty_list_card.dart), [ListErrorCard](../lib/src/core/widgets/feedback/list_error_card.dart) va [InlineLoadingIndicator](../lib/src/core/widgets/feedback/inline_loading_indicator.dart). [InlineRetryMessage](../lib/src/core/widgets/feedback/inline_retry_message.dart) faqat berilgan qayta yuklash funksiyasini chaqiradi. |
| Formadagi xato | [InlineErrorMessage](../lib/src/core/widgets/feedback/inline_error_message.dart) validator qaytargan xabarni ko‘rsatadi. |
| Sana va davr | [DateFilterHeader](../lib/src/core/widgets/filters/date_filter_header.dart), [CalendarPeriodHeader](../lib/src/core/widgets/pickers/calendar_period_header.dart) va [CalendarPeriodCell](../lib/src/core/widgets/pickers/calendar_period_cell.dart). Davr qadamini sahifa belgilaydi. |
| Audio va video | [AudioProgressBar](../lib/src/core/widgets/display/audio_progress_bar.dart) uchun `onChanged` berilmasa, vaqtni surib bo‘lmaydi. [MediaLoadError](../lib/src/features/chat/presentation/widgets/media_load_error.dart) media yuklanmaganda ishlatiladi. |
| Printer va tarozi qidiruvi | [DeviceSearchCard](../lib/src/core/widgets/feedback/device_search_card.dart) qidiruv holatini belgi yoki jarayon indikatori bilan ko‘rsatadi. |
| Skaner | [ScannerShade](../lib/src/core/widgets/scanner/scanner_shade.dart) kamera ustidagi gradientni chizadi. [scanFeedback](../lib/src/core/widgets/scanner/scan_feedback.dart) yuklanish va xato holatlarini ro‘yxatga qo‘shadi. |
| Chop etish | [PrinterSelectionRow](../lib/src/core/widgets/printing/printer_selection_row.dart) mahalliy printerda Wi-Fi ro‘yxatini yashira oladi. |

### Modul ichida qayta ishlatiladigan qismlar

| Vazifa | Komponent va mas’uliyati |
| --- | --- |
| Jo‘natma | [DispatchStatusBadge](../lib/src/features/shared/presentation/widgets/dispatch_status_badge.dart), [PendingDispatchRow](../lib/src/features/shared/presentation/widgets/pending_dispatch_row.dart), [DispatchRecordList](../lib/src/features/shared/presentation/widgets/dispatch_record_list.dart) va [DispatchRecordSummary](../lib/src/features/shared/presentation/widgets/dispatch_record_summary.dart). Qabul qilingan miqdorni ko‘rsatishni ro‘yxat belgilaydi. |
| Bo‘yoq so‘rovlari | [PaintRequestListPage](../lib/src/features/boyoqchi/presentation/widgets/paint_request_list_page.dart) va [PaintRequestCard](../lib/src/features/boyoqchi/presentation/widgets/paint_request_card.dart) ro‘yxat va ochilishni boshqaradi. Qaytarish va Astatka amallari alohida uzatiladi. |
| QR va ombor | [QrScannerPage](../lib/src/core/widgets/scanner/qr_scanner_page.dart) kamera ko‘rinishini beradi. Sessiya va kod talqini chaqiruvchida. [StockLookupActions](../lib/src/features/werka/presentation/widgets/stock_lookup_actions.dart), [QrReportSummaryCard](../lib/src/features/production/presentation/progress_qr/qr_report_summary_card.dart) va [showMissingWipQrDialog](../lib/src/features/shared/presentation/widgets/missing_wip_qr_dialog.dart) natijaga qarab tanlanadi. |
| Holat va arxiv | [StatusListPage](../lib/src/features/shared/presentation/status_list_page.dart) qayta yuklashda mavjud qatorlarni saqlaydi. [ArchiveCalendarPage](../lib/src/features/werka/presentation/widgets/archive_calendar_page.dart) va [ArchiveDatePicker](../lib/src/features/werka/presentation/widgets/archive_date_picker.dart) arxiv davrlarini ko‘rsatadi. |
| Jo‘natma natijasi | [DispatchSuccessPage](../lib/src/features/werka/presentation/widgets/dispatch_success_page.dart) bitta yoki bir nechta natijada ishlatiladi. Qaytish manzili parametr sifatida beriladi. |
| Material varianti | [MaterialVariantFields](../lib/src/features/shared/presentation/widgets/material_variant_fields.dart) mikron va sonli qiymatni joylashtiradi. GSM hamda koeffitsiyent tekshiruvlari o‘z formalarida qoladi. |
| Ish amallari | [WorkStatusActions](../lib/src/features/production/presentation/widgets/work_status_actions.dart) faqat sahifa ruxsat bergan amallarni chiqaradi. Xarita tugunlari uchun [tahrirlash formasi](../lib/src/features/production/presentation/map_editor/node_editor_form.dart) xarita muharriri kutubxonasiga tegishli. |
| Telegram ulanishi | [ConnectionSettingsForm](../lib/src/features/admin/telegram/presentation/connection_settings_form.dart) identifikator, yashirin qiymat, izoh va xatoni ko‘rsatadi. Bot va Userbot alohida tekshiriladi. |
| Mahsulot guruhi | [ItemGroupPickerField](../lib/src/features/catalog/presentation/widgets/item_group_picker.dart) guruh va ota guruhni tanlash uchun ishlatiladi. Faqat qidiruv oynasi kerak bo‘lsa, `showItemGroupPicker` yetarli. |
| Ta’minotchiga mahsulot biriktirish | [SupplierItemsPage](../lib/src/features/admin/presentation/widgets/supplier_items_page.dart) uchun `.available` qo‘shish, `.assigned` olib tashlash amalini beradi. Ikkalasi [SupplierItemsTable](../lib/src/features/admin/presentation/widgets/supplier_items_table.dart) jadvalidan foydalanadi. Serverga so‘rovni sahifa uzatadi. |
| Mijoz oynalari | [ContentPanel](../lib/src/features/customer/presentation/widgets/content_panel.dart) mijozning bosh sahifasi va bildirishnomalaridagi karta uchun ishlatiladi. |

## Logika va ruxsatlar

- Ro‘yxat va tafsilotda bir xil matn chiqarish uchun mavjud funksiyadan foydalaning. [paintRequestOrderLabel](../lib/src/features/boyoqchi/logic/paint_request_labels.dart) buyurtma nomi va kodini birlashtiradi. [rawSplitTitle, rawSplitSubtitle, rawSplitTime va rawSplitIssueTime](../lib/src/features/raw_material_split/logic/history_labels.dart) rulon bo‘linishi va vaqtini ko‘rsatadi. [archiveTitle](../lib/src/features/werka/presentation/archive_title.dart) arxiv turiga va tanlangan davrga mos sarlavha qaytaradi.
- Sahifaga ma’lumot uzatish uchun modelni import qiling. Masalan, [RawMaterialAssignmentArgs](../lib/src/features/raw_materials/models/raw_material_assignment_args.dart) shtrix-kodni uzatadi.
- Modulga xos UI `presentation/` ichida, mustaqil qoidalar `logic/` ichida turadi. Masalan, [mahsulot yaratish qoidalari](../lib/src/features/catalog/logic/item_creation.dart) va [buyurtma hisoblari](../lib/src/features/production/logic/order_calculation.dart).
- Rolga xos farqlar tegishli modul ichida ajratilgan. [Ishchi navbati](../lib/src/features/production/logic/worker/order_card_tone.dart), [sotuv menejeri menyusi](../lib/src/features/management/logic/sales_manager/home_actions.dart), [brigader vakolatlari](../lib/src/features/directory/logic/brigader/role_access.dart) va [material ta’minotchisining guruh cheklovi](../lib/src/features/raw_materials/logic/material_taminotchi/assignment_scope.dart) bunga misol.
- [Ma’lumot olish](../lib/src/features/directory/data/user_directory_repository.dart) va [sessiya keshini](../lib/src/features/directory/state/user_directory_cache.dart) alohida saqlang. Boshqa sahifaga shu ma’lumot kerak bo‘lsa, mavjud repozitoriydan foydalaning.
- Navigatsiyada [AppRoutes](../lib/src/app/app_routes.dart) va [RouteAccess.canOpen](../lib/src/app/access/route_access.dart) ishlatiladi. `AppRoutes.adminHome` kabi amaldagi marshrut identifikatorlari saqlanadi. Menyuda sahifani ko‘rsatishdan oldin `RouteAccess.canOpen(routeName)` bilan ruxsatni tekshiring.

### Bir nechta modul ishlatadigan qoidalar

| Vazifa | Qayerda ishlatiladi |
| --- | --- |
| Mahsulotlarni saralash | [Mahsulot va mijoz bo‘yicha tartib](../lib/src/features/catalog/logic/item_option_order.dart) API va tanlash oynalarida bir xil. |
| Rolni o‘qish va yozish | [UserRole](../lib/src/features/shared/models/app_models_declarations_part_01.dart) kod va nomni saqlaydi. Ekran uchun `userRoleLabel`, so‘rov uchun `userRoleToJson` ishlating. |
| Bildirishnoma tarixi | [syncNotificationHistory va hideNotifications](../lib/src/core/notifications/store/notification_history.dart) profilga tegishli yozuvlarni yangilaydi. [Tasdiqlash oynasi](../lib/src/features/shared/presentation/clear_notifications.dart) hisob o‘zgarganda amalni bekor qiladi. |
| Rulon va paddon vazni | [wipWeightUnits](../lib/src/features/shared/logic/wip_weights.dart) rulonning brutto, bobina va netto vaznini hisoblaydi. [PaddonProductSummary](../lib/src/features/paddons/presentation/widgets/paddon_product_summary.dart) har bir mahsulot uchun rulon soni va jami netto vaznni ko‘rsatadi. |
| Director uchun ishchi hisoboti | [StaffWork](../lib/src/features/management/logic/staff_work.dart) xodim, bo‘lim va apparat bo‘yicha miqdorlarni ajratadi. [Xodim kartasi](../lib/src/features/management/presentation/staff_work_report.dart) rulonlar va chiqindilar uchun WorkerOutputHistory, CSV uchun staffWorkCsv, Qadoqdagi bitta ishchi va apparat uchun [showProductionReportFiles](../lib/src/features/management/presentation/production_report_screen.dart) orqali ERP eksportini ishlatadi. |
| Tugallangan ishlar hisoboti | [WorkerOutputHistory, WorkerOutputSummary, WorkerOutputTotalLine va WorkerOutputCard](../lib/src/features/shared/presentation/widgets/worker_output_history.dart) standart va tayyorlov ishchisida umumiy hisobot, jamilar, raqamlangan kartalar va QR orqali qidiruvni beradi. Ma’lumotlar va amallar rol sahifasidan uzatiladi. |
| Ishchi chiqargan rulonlar | [WorkerOutputActions va showWorkerOutputQr](../lib/src/features/shared/presentation/widgets/worker_wip_details_sheet.dart) WIP, asosiy tayyorlov va tayyorlov rezkasida rulonni bosish, bosib turish, QR oynasi va printer tanlashni boshqaradi. Har bir modul o‘z yorlig‘ini chop etadi. |
| WIP QR’ni qayta chop etish | Printer tanlangach [reprintWipQr](../lib/src/features/production/data/wip_qr_reprint.dart) server javobini va mahalliy chop etishni tekshiradi. |
| Qayta urinish | [EarliestRetryTimer](../lib/src/core/timers/earliest_retry_timer.dart) bitta navbat uchun eng yaqin vaqtni saqlaydi. Mustaqil navbatlar alohida taymer ishlatadi. |
| Sozlamalarni saqlash | [SwitchSettingsController](../lib/src/features/admin/state/switch_settings_controller.dart) hisob, ruxsat va qayta o‘qishni tekshiradi. [RemoteSwitchSettingsCard](../lib/src/features/admin/presentation/widgets/remote_switch_settings_card.dart) ekrandagi holatni boshqaradi. |

### API so‘rovlari

`MobileApi` ichida HTTP 200 va JSON qaytaradigan oddiy so‘rovlar uchun [umumiy funksiyalar](../lib/src/core/api/mobile_api_json.dart) bor. Ro‘yxatlar uchun `_getJsonList`, bitta obyekt uchun `_requestJsonObject` ishlatiladi. Manzil, HTTP usuli, model, sinov ma’lumotlari va xato talqini tegishli modulda qoladi.

[Partiyani boshqarish](../lib/src/core/api/gscale/mobile_api_gscale_declarations_part_01.dart) xato javobidagi qo‘shimcha tafsilotlarni ham o‘qiydi. [Tayyorlov sahifalari](../lib/src/core/api/preparation/mobile_api_preparation_production.dart) profil va qaytgan identifikatorni tekshiradi. [Buyurtma ro‘yxati](../lib/src/core/api/admin/mobile_api_admin_order_page.dart) uchun `toPresentationOrder()` faqat ko‘rsatishga yetarli. Tahrirlashdan oldin to‘liq yozuvni oling.

[Arxitektura testi](../test/reusable_components_architecture_test.dart) umumiy UI va logika orasidagi bevosita bog‘liqliklarni tekshiradi.

```sh
accord-ssd v2 flutter test --no-pub test/reusable_components_architecture_test.dart test/route_access_test.dart
```

## UI takrorlarini tekshirish

Yangi komponent yaratishdan oldin katalogdan shu vazifani bajaradigan komponentni qidiring. O‘zgarishdan so‘ng quyidagi tekshiruvni bajaring.

```sh
accord-ssd v2 make check-ui-reuse
```

[UI tekshiruvi](../tool/ui_reuse/lib/ui_reuse.dart) alohida Dart paketida ishlaydi va Dart 3.13 yoki yangiroq 3.x versiyasini talab qiladi. GitHub Actions ham tegishli fayllar o‘zgarganida shu buyruqni bajaradi.

Tekshiruv `build` va `Widget` yoki `PreferredSizeWidget` qaytaradigan funksiyalarning tuzilishini solishtiradi. Boshqa nom bilan ko‘chirilgan komponent yoki sahifa ichiga ko‘chirilgan nusxa topilsa, fayllar va satrlar ko‘rsatiladi. Umumiy qismini mavjud komponentda saqlang. Rolga xos qiymat va amallarni parametr orqali uzating.

```sh
accord-ssd v2 make check-ui-reuse UI_REUSE_FLAGS=--show-inline
```

Bu rejim turli sahifalar ichidagi o‘xshash bo‘laklarni ham ko‘rsatadi. Ular sinovni to‘xtatmaydi. Har birida vazifa, holat va foydalanuvchi amallarini alohida solishtiring. Juda kichik bo‘laklar yoki turlicha kod bilan chizilgan bir xil ko‘rinishlar tekshiruvdan o‘tib ketishi mumkin.
