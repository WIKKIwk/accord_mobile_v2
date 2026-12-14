import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _domains = {
  'catalog',
  'directory',
  'management',
  'paddons',
  'production',
  'raw_materials',
};

final _directive = RegExp(
  r'''^\s*(?:import|export|part(?:\s+of)?|if\s*\(dart\.library\.\w+\))\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

const _package = 'package:accord_mobile_v2/';
final _lib = Directory('lib').absolute.uri;

String _target(File source, String uri) {
  final target = uri.startsWith(_package)
      ? _lib.resolve(uri.substring(_package.length))
      : source.absolute.uri.resolve(uri);
  if (target.isScheme('file') && target.path.startsWith(_lib.path)) {
    return target.path.substring(_lib.path.length);
  }
  return uri;
}

List<String> _violations(
  Iterable<String> roots,
  bool Function(String target) forbidden,
) {
  final issues = <String>[];
  var checkedFiles = 0;
  for (final folder in roots) {
    final directory = Directory('lib/src/$folder');
    if (!directory.existsSync()) continue;
    for (final file in directory
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      checkedFiles++;
      for (final match in _directive.allMatches(file.readAsStringSync())) {
        final dependency = _target(file, match.group(1)!);
        if (forbidden(dependency)) issues.add('$file -> $dependency');
      }
    }
  }
  expect(checkedFiles, isPositive, reason: 'No Dart files found in $roots');
  return issues..sort();
}

void main() {
  test('shared logic, data and session state stay independent of screens', () {
    final roots = [
      'app/access',
      'core/api',
      'core/customer',
      'core/notifications/store',
      'core/timers',
      'features/admin/state',
      'features/shared/models',
      'core/scanner',
      'core/printing',
      'core/search',
      for (final domain in _domains)
        for (final layer in ['logic', 'models', 'data', 'state', 'reports'])
          'features/$domain/$layer',
    ];
    final issues = _violations(
        roots,
        (target) =>
            target.contains('/presentation/') ||
            target.startsWith('src/core/widgets/') ||
            target == 'src/app/app_router.dart' ||
            const {
              'package:material_ui/material_ui.dart',
              'package:cupertino_ui/cupertino_ui.dart',
              'package:flutter/material.dart',
              'package:flutter/cupertino.dart',
              'package:flutter/widgets.dart',
            }.contains(target));
    expect(issues, isEmpty);
  });

  test('shared features can open routes without depending on the admin UI', () {
    final issues = _violations(
        [
          'core/widgets',
          'features/shared',
          'features/material_taminotchi',
          for (final domain in _domains) 'features/$domain',
        ],
        (target) =>
            target.startsWith('src/features/admin/') ||
            target == 'src/app/app_router.dart');
    expect(issues, isEmpty);
  });

  test('reusable controls do not import feature screens', () {
    final issues = _violations(
      ['core/widgets'],
      // The app shell launches the common account switcher.
      (target) =>
          target.startsWith('src/features/') &&
          target.contains('/presentation/') &&
          target !=
              'src/features/auth/presentation/account_switcher_launcher.dart',
    );
    expect(issues, isEmpty);
  });
}
