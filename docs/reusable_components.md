# Accord Mobile V2’da umumiy komponentlarni topish

Avval vazifa bo‘yicha nomni qidiring. Masalan, «Brigader sahifasida kunlik jami uchun `SummaryCard` ishlat» yoki «Buyurtmani tanlashda `M3AsyncPickerSheet` ishlat». Rol sahifaning kontekstini bildiradi. Komponentning nomi uning vazifasini bildiradi.

## Bir nechta modulda ishlatiladigan UI

| Vazifa | Import uchun fayl |
| --- | --- |
| Jami yoki asosiy ko‘rsatkich | [SummaryCard](../lib/src/core/widgets/cards/summary_card.dart) |
| Katalog qatori | [CatalogListRow](../lib/src/core/widgets/lists/catalog_list_row.dart) |
| Matn bo‘yicha qidirish | [AppSearchField](../lib/src/core/widgets/forms/app_search_field.dart) |
| Filtrni ochish va tanlash | [ExpandableFilterChip](../lib/src/core/widgets/filters/expandable_filter_chip.dart) |
| Telefon raqamini kiritish | [InlinePhoneField](../lib/src/core/widgets/forms/inline_phone_field.dart) |
| Mahalliy ro‘yxat yoki serverdan tanlash | [M3PickerSheet va M3AsyncPickerSheet](../lib/src/core/widgets/pickers/m3_picker_sheet.dart) |
| Bo‘limlar orasida o‘tish | [SurfaceTabBar](../lib/src/core/widgets/navigation/surface_tab_bar.dart) |
| Amallar menyusi | [FabActionMenu va FabOverlayActionMenu](../lib/src/core/widgets/navigation/fab_action_menu.dart) |
| Yuqorida xabar ko‘rsatish | [showTopNotice](../lib/src/core/widgets/feedback/top_notice.dart) |
| Buyurtma rasmi | [OrderImageThumb va OrderCoverImage](../lib/src/features/shared/presentation/widgets/order_image_thumb.dart) |
| Skaner holati va chirog‘i | [ScanStatusPill](../lib/src/core/widgets/scanner/scan_status_pill.dart) va [ScannerTorchButton](../lib/src/core/widgets/scanner/scanner_torch_button.dart) |

## Bir nechta rol ishlatadigan sahifalar

| Vazifa | Sahifa yoki komponent |
| --- | --- |
| Bosh menyu va jo‘natmalar tarixi | [ManagementHomeScreen](../lib/src/features/management/presentation/management_home_screen.dart) va [DispatchActivityScreen](../lib/src/features/management/presentation/dispatch_activity_screen.dart) |
| Ishlab chiqarish navbatlari | [ProductionOrdersScreen](../lib/src/features/production/presentation/orders/production_orders_screen.dart) uchun `.workerQueue`, `.supplySequence`, `.qolipTasks` yoki `.materialTasks` |
| Ochiq buyurtmalar ro‘yxati va boshlang‘ich WIP | [OpenedOrderList](../lib/src/features/production/presentation/widgets/opened_order_list.dart) va [OpeningWipScreen](../lib/src/features/production/presentation/opening_wip/opening_wip_screen.dart) |
| Buyurtma hisobi va texnologik xarita | [OrderCalculatorScreen](../lib/src/features/production/presentation/calculator/order_calculator_screen.dart) va [ProductionMapEditorScreen](../lib/src/features/production/presentation/map_editor/production_map_editor_screen.dart) |
| QR va paddon tafsilotlari | [ProgressQrScanScreen](../lib/src/features/production/presentation/progress_qr/progress_qr_scan_screen.dart) va [PaddonDetailScreen](../lib/src/features/paddons/presentation/detail/paddon_detail_screen.dart) |
| Katalog va mahsulot qo‘shish | [ItemCatalogScreen](../lib/src/features/catalog/presentation/item_catalog_screen.dart), [ItemCatalogList](../lib/src/features/catalog/presentation/widgets/item_catalog_list.dart) va [ItemCreationForm](../lib/src/features/catalog/presentation/widgets/item_creation_form.dart) |
| Foydalanuvchilar | [UserDirectoryScreen](../lib/src/features/directory/presentation/users/user_directory_screen.dart) va [UserCreateScreen](../lib/src/features/directory/presentation/create/user_create_screen.dart) |
| Mijoz yoki ta’minotchi yaratish | [PartyCreateScreen](../lib/src/features/directory/presentation/create/party_create_screen.dart) uchun `.customer` yoki `.supplier` |
| Mijoz yoki xomashyo ta’minotchisi tafsilotlari | [PartyDetailScreen](../lib/src/features/directory/presentation/party/party_detail_screen.dart) uchun `.customer` yoki `.materialSupplier` |
| Xomashyo biriktirish | [RawMaterialAssignmentPanel](../lib/src/features/raw_materials/presentation/assignment/raw_material_assignment_panel.dart) va [RawMaterialSettingsScreen](../lib/src/features/raw_materials/presentation/settings/raw_material_settings_screen.dart) |

## Logika va ruxsatlar

- Sahifaga ma’lumot uzatish uchun modelni import qiling. Masalan, [RawMaterialAssignmentArgs](../lib/src/features/raw_materials/models/raw_material_assignment_args.dart) shtrix-kodni uzatadi.
- Modulga xos UI `presentation/` ichida, mustaqil qoidalar `logic/` ichida turadi. Masalan, [mahsulot yaratish qoidalari](../lib/src/features/catalog/logic/item_creation.dart) va [buyurtma hisoblari](../lib/src/features/production/logic/order_calculation.dart).
- Rolga xos farqlar tegishli modul ichida ajratilgan. [Ishchi navbati](../lib/src/features/production/logic/worker/order_card_tone.dart), [sotuv menejeri menyusi](../lib/src/features/management/logic/sales_manager/home_actions.dart), [brigader vakolatlari](../lib/src/features/directory/logic/brigader/role_access.dart) va [material ta’minotchisining guruh cheklovi](../lib/src/features/raw_materials/logic/material_taminotchi/assignment_scope.dart) bunga misol.
- [Ma’lumot olish](../lib/src/features/directory/data/user_directory_repository.dart) va [sessiya keshini](../lib/src/features/directory/state/user_directory_cache.dart) alohida saqlang. Boshqa sahifaga shu ma’lumot kerak bo‘lsa, mavjud repozitoriydan foydalaning.
- Navigatsiyada [AppRoutes](../lib/src/app/app_routes.dart) va [RouteAccess.canOpen](../lib/src/app/access/route_access.dart) ishlatiladi. `AppRoutes.adminHome` kabi amaldagi marshrut identifikatorlari saqlanadi. Menyuda sahifani ko‘rsatishdan oldin `RouteAccess.canOpen(routeName)` bilan ruxsatni tekshiring.

[Arxitektura testi](../test/reusable_components_architecture_test.dart) umumiy UI va logika orasidagi bevosita bog‘liqliklarni tekshiradi.

```sh
accord-ssd v2 flutter test --no-pub test/reusable_components_architecture_test.dart test/route_access_test.dart
```
