import 'dart:async';
import 'dart:convert';

import 'package:accord_mobile_v2/src/core/cache/order_image_cache.dart';
import 'package:accord_mobile_v2/src/core/cache/order_image_disk_store_stub.dart';
import 'package:accord_mobile_v2/src/core/localization/app_localizations.dart';
import 'package:accord_mobile_v2/src/core/session/session.dart';
import 'package:accord_mobile_v2/src/core/test_mode/test_mode_controller.dart';
import 'package:accord_mobile_v2/src/core/widgets/display/image_fade.dart';
import 'package:accord_mobile_v2/src/core/widgets/display/order_image_provider.dart';
import 'package:accord_mobile_v2/src/features/catalog/presentation/item_catalog_screen.dart';
import 'package:accord_mobile_v2/src/features/catalog/state/item_catalog_cache.dart';
import 'package:accord_mobile_v2/src/features/admin/presentation/admin_item_detail_screen.dart';
import 'package:accord_mobile_v2/src/features/shared/models/app_models.dart';
import 'package:accord_mobile_v2/src/features/shared/presentation/widgets/order_image_viewer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await TestModeController.instance.setEnabled(false);
    OrderImageCache.debugOverride =
        OrderImageCache(disk: createOrderImageDiskStore());
    AppSession.instance.token = 'token';
    AppSession.instance.profile = const SessionProfile(
      role: UserRole.admin,
      displayName: 'Admin',
      legalName: 'Admin',
      ref: 'ADMIN-FINISHED',
      phone: '',
      avatarUrl: '',
      capabilities: ['admin.access', 'catalog.item.bulk_move'],
    );
  });

  tearDown(() async {
    await OrderImageCache.instance.clear();
    OrderImageCache.debugOverride = null;
    AppSession.instance.token = null;
    AppSession.instance.profile = null;
  });

  registerFinishedImageTest(useCover: false);
  registerFinishedImageTest(useCover: true);

  testWidgets('cover replacement saves only after confirmation',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final asset =
        await rootBundle.load('assets/branding/accord_pdf_wordmark.png');
    final bytes =
        asset.buffer.asUint8List(asset.offsetInBytes, asset.lengthInBytes);
    final uploads = <http.Request>[];
    final actions = find.byKey(const ValueKey('admin-finished-item-actions'));
    final replace = find.byKey(const ValueKey('admin-finished-action-cover'));
    final confirm = find.byKey(const ValueKey('admin-item-cover-confirm'));

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: AdminItemDetailScreen(
          itemCode: 'ITEM-FG',
          pickCoverImage: () async => XFile.fromData(bytes),
        ),
      ));
      await tester.pumpAndSettle();

      Future<void> openPreview() async {
        await tester.tap(actions);
        await tester.pumpAndSettle();
        await tester.tap(replace);
        await tester.pumpAndSettle();
        expect(confirm, findsOneWidget);
        expect(uploads, isEmpty);
      }

      await openPreview();
      await tester.tap(find.text('Bekor qilish'));
      await tester.pumpAndSettle();
      expect(uploads, isEmpty);
      await openPreview();
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      final upload = uploads.single;
      expect(upload.url.queryParameters, {
        'code': 'ITEM-FG',
        'expected_image_id': 'old-cover',
      });
      expect(upload.bodyBytes, bytes);
      final photo = find.byKey(const ValueKey('admin-finished-item-image'));
      final fade = tester.widget<ImageFade>(
        find.descendant(of: photo, matching: find.byType(ImageFade)),
      );
      expect((fade.image as OrderImageProvider).url,
          contains('image_id=new-cover'));
    },
        () => MockClient((request) async {
              if (request.method == 'PUT' &&
                  request.url.path.endsWith('/items/image')) {
                uploads.add(request);
                return http.Response(
                  '{"cover_image_id":"new-cover","updated_at_unix":1720000060}',
                  200,
                );
              }
              if (request.url.path.endsWith('/items/detail')) {
                return http.Response(
                  '{"code":"ITEM-FG","name":"Product","is_finished_goods":true,'
                  '"item_group":"Tayyor mahsulot","cover_image_id":"old-cover"}',
                  200,
                );
              }
              return http.Response.bytes(bytes, 200,
                  headers: {'content-type': 'image/png'});
            }));
  });

  testWidgets('finished item list loads visible thumbnails and keeps selection',
      (tester) async {
    ItemCatalogCache.instance.clear();
    addTearDown(ItemCatalogCache.instance.clear);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final photo =
        await rootBundle.load('assets/branding/accord_pdf_wordmark.png');
    final requests = <Uri>[];

    await http.runWithClient(() async {
      await tester.pumpWidget(const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: ItemCatalogScreen(),
      ));
      await tester.pumpAndSettle();

      final cover = find.byKey(const ValueKey('admin-item-select-ITEM-0'));
      final withoutCover =
          find.byKey(const ValueKey('admin-item-select-ITEM-1'));
      final image =
          find.descendant(of: cover, matching: find.byType(ImageFade));
      await tester.runAsync(() async {
        final provider = tester.widget<ImageFade>(image).image;
        final ready = Completer<void>();
        final stream = provider.resolve(ImageConfiguration.empty);
        final listener = ImageStreamListener(
          (_, __) {
            if (!ready.isCompleted) ready.complete();
          },
          onError: (error, stack) {
            if (!ready.isCompleted) ready.completeError(error, stack);
          },
        );
        stream.addListener(listener);
        try {
          await ready.future.timeout(const Duration(seconds: 5));
        } finally {
          stream.removeListener(listener);
        }
      });
      await tester.pumpAndSettle();
      expect(
        find.descendant(
            of: image, matching: find.byKey(const ValueKey('image'))),
        findsOneWidget,
      );
      expect(
        find.descendant(
            of: withoutCover, matching: find.byIcon(Icons.inventory_2_rounded)),
        findsOneWidget,
      );
      final images =
          requests.where((uri) => uri.path.endsWith('/items/image/view'));
      expect(images.single.queryParameters, {
        'code': 'ITEM-0',
        'image_id': 'cover-0',
        'variant': 'thumb-v1',
      });
      expect(
          requests.any((uri) => uri.path.endsWith('/items/detail')), isFalse);

      await tester.longPress(cover);
      await tester.pumpAndSettle();
      expect(
          find.byKey(const ValueKey('admin-items-move-fab')), findsOneWidget);
      expect(
        find.descendant(of: cover, matching: find.byIcon(Icons.check_rounded)),
        findsOneWidget,
      );
    },
        () => MockClient((request) async {
              final uri = request.url;
              requests.add(uri);
              if (uri.path.endsWith('/items/image/view')) {
                return http.Response.bytes(photo.buffer.asUint8List(), 200);
              }
              if (uri.path.endsWith('/admin/items/uoms')) {
                return http.Response('["Kg"]', 200);
              }
              if (uri.path.endsWith('/admin/items')) {
                expect(uri.queryParameters['include_images'], 'true');
                return http.Response(
                    jsonEncode([
                      for (var index = 0; index < 60; index++)
                        {
                          'code': 'ITEM-$index',
                          'name': 'Item $index',
                          'item_group': 'Tayyor mahsulot',
                          if (index == 0 || index == 59)
                            'cover_image_id': 'cover-$index',
                        },
                    ]),
                    200);
              }
              return http.Response('[]', 200);
            }));
  });
}

void registerFinishedImageTest({required bool useCover}) {
  testWidgets(
      'finished item can enlarge its ${useCover ? 'cover' : 'legacy order'} image',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final image =
        await rootBundle.load('assets/branding/accord_pdf_wordmark.png');
    final requests = <Uri>[];
    final fullImageRequested = Completer<void>();
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('uz'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AdminItemDetailScreen(itemCode: 'ITEM-FG'),
      ));
      await tester.pumpAndSettle();

      expect(find.text('ITEM-FG'), findsOneWidget);
      expect(find.byIcon(Icons.inventory_2_rounded), findsNothing);
      final badge = tester.widget<DecoratedBox>(
          find.byKey(const ValueKey('admin-finished-item-badge')));
      final decoration = badge.decoration as BoxDecoration;
      expect(decoration.border, isNull);
      expect((decoration.borderRadius as BorderRadius).topLeft.x,
          greaterThan(100));

      final photo = find.byKey(const ValueKey('admin-finished-item-image'));
      final imageFade = tester.widget<ImageFade>(
          find.descendant(of: photo, matching: find.byType(ImageFade)));
      final provider = imageFade.image as OrderImageProvider;
      final uri = Uri.parse(provider.url);
      if (useCover) {
        expect(uri.queryParameters['code'], 'ITEM-FG');
        expect(uri.queryParameters['image_id'], 'cover-42');
      } else {
        expect(uri.queryParameters['order_id'], 'order-42');
      }
      expect(uri.queryParameters['variant'], 'thumb-v1');
      await tester.runAsync(() async {
        final resolved = Completer<void>();
        final stream = provider.resolve(ImageConfiguration.empty);
        final listener = ImageStreamListener(
          (_, __) {
            if (!resolved.isCompleted) resolved.complete();
          },
          onError: (error, stack) {
            if (!resolved.isCompleted) resolved.completeError(error, stack);
          },
        );
        stream.addListener(listener);
        try {
          await resolved.future.timeout(const Duration(seconds: 5));
        } finally {
          stream.removeListener(listener);
        }
      });
      await tester.pumpAndSettle();
      expect(
        find.descendant(
            of: photo, matching: find.byKey(const ValueKey('image'))),
        findsOneWidget,
      );
      final detailRequests = requests
          .where((uri) => uri.path.endsWith('/admin/items/detail'))
          .toList();
      expect(detailRequests, hasLength(1));
      expect(detailRequests.single.queryParameters['include_image'], 'true');
      final images = requests.where((uri) => uri.path.endsWith('/view'));
      expect(
          images.single.path,
          useCover
              ? '/v1/mobile/admin/items/image/view'
              : '/v1/mobile/admin/production-maps/order-image/view');

      await tester.longPress(photo);
      await tester.pumpAndSettle();
      final viewer = tester.widget<OrderImageViewer>(
        find.byType(OrderImageViewer),
      );
      final fullImage = viewer.image as OrderImageProvider;
      final fullUri = uri.replace(
        queryParameters: Map.of(uri.queryParameters)..remove('variant'),
      );
      expect(fullImage.url, fullUri.toString());
      await tester.runAsync(
        () => fullImageRequested.future.timeout(const Duration(seconds: 5)),
      );
      expect(images, hasLength(2));
      expect(images.last.toString(), fullImage.url);
      await tester.tap(find.byKey(const ValueKey('order-image-close')));
      await tester.pumpAndSettle();
      expect(find.byType(OrderImageViewer), findsNothing);
      expect(photo, findsOneWidget);

      await tester.binding.setSurfaceSize(const Size(320, 640));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
        () => MockClient((request) async {
              requests.add(request.url);
              if (request.url.path.endsWith('/admin/items/detail')) {
                return http.Response(
                    jsonEncode({
                      'code': 'ITEM-FG',
                      'name': 'ITEM-FG',
                      'uom': 'Kg',
                      'item_group': 'Tayyor mahsulot',
                      'is_finished_goods': true,
                      'created_at_unix': 1720000000,
                      'updated_at_unix': 1720000060,
                      'order_image_order_id': 'order-42',
                      if (useCover) 'cover_image_id': 'cover-42',
                    }),
                    200);
              }
              if (request.url.path.endsWith('/admin/items/image/view') ||
                  request.url.path
                      .endsWith('/admin/production-maps/order-image/view')) {
                if (!request.url.queryParameters.containsKey('variant') &&
                    !fullImageRequested.isCompleted) {
                  fullImageRequested.complete();
                }
                return http.Response.bytes(
                  image.buffer
                      .asUint8List(image.offsetInBytes, image.lengthInBytes),
                  200,
                  headers: {'content-type': 'image/png'},
                );
              }
              return http.Response('', 404);
            }));
  });
}
