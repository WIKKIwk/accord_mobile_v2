import 'dart:io';

import 'package:ui_reuse/ui_reuse.dart';

void main(List<String> args) {
  const report = '--show-inline';
  if (args.length != 1 && !(args.length == 2 && args.last == report)) {
    stderr.writeln('Usage: check.dart <source-directory> [--show-inline]');
    exitCode = 64;
    return;
  }

  final source = Directory(args.first);
  final files =
      source
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (files.isEmpty) throw StateError('No Dart files in ${source.path}');
  final check = UiReuseCheck();
  for (final file in files) {
    check.add(file.path, file.readAsStringSync());
  }
  final matches = check.duplicates.toList();
  stdout.writeln(
    'Scanned ${files.length} Dart files. Found ${matches.length} duplicate UI groups.',
  );
  for (final sites in matches) {
    _describe(stderr, 'Repeated widget tree', sites);
  }
  if (matches.isNotEmpty) {
    stderr.writeln(
      'Check docs/reusable_components.md and reuse the existing widget or extract the common layout.',
    );
    exitCode = 1;
  }
  if (args.contains(report)) {
    for (final sites in check.inlineCandidates) {
      _describe(stdout, 'Similar inline layouts (review only)', sites);
    }
  }
}

void _describe(IOSink sink, String title, List<Site> sites) {
  sink.writeln(title);
  for (final site in sites) {
    sink.writeln('  ${site.path}:${site.line}  ${site.owner}');
  }
}
