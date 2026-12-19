import 'dart:convert';
import 'dart:io';

import 'package:accord_mobile_v2/src/core/cache/production_snapshot_store.dart';
import 'package:accord_mobile_v2/src/core/cache/production_snapshot_store_native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final key in [
    'admin-pages-v2',
    '["canonical-queue-v1",true,false,false,10,""]'
  ]) {
    test('incremental disk journal, repair and logout for $key', () async {
      final directory = await Directory.systemTemp.createTemp('accord-queue-');
      addTearDown(() => directory.delete(recursive: true));
      ProductionSnapshotStore open() => ProductionSnapshotStore(
          backend: FileProductionSnapshotBackend(directory: directory));
      const scope = 'secret-account';
      final before = {
        'schema': 1,
        'rows': {for (var i = 0; i < 5000; i++) 'id-$i': 'pending'}
      };
      final after = {
        'schema': 1,
        'rows': {...(before['rows'] as Map), 'id-12': 'tugadi 😀'}
      };
      final store = open();
      await store.write(scope: scope, key: key, value: before);
      final file = (await directory.list().single) as File;
      final checkpoint = await file.readAsString();
      expect(checkpoint, isNot(contains(scope)));
      await store.write(scope: scope, key: key, value: after);
      final journal = await file.readAsString();
      expect(journal, startsWith(checkpoint));
      expect(journal.length - checkpoint.length, lessThan(6000));
      final restarted = open();
      expect(await restarted.read(scope: 'other', key: key), isNull);
      expect(await restarted.read(scope: scope, key: key), after);
      await file.writeAsString('\nbroken', mode: FileMode.append);
      final repaired = open();
      expect(await repaired.read(scope: scope, key: key), after);
      await repaired.write(scope: scope, key: key, value: before);
      expect(await open().read(scope: scope, key: key), before);
      final reassigned = {
        ...before,
        'snapshot': {'epoch': 'same', 'scope': 'new-assignment'}
      };
      await repaired.write(scope: scope, key: key, value: reassigned);
      expect((await file.readAsLines()), hasLength(3));
      expect(await open().read(scope: scope, key: key), reassigned);
      final generation = repaired.generation;
      await repaired.clear();
      await repaired.writeEncoded(
          scope: scope,
          key: key,
          valueJson: jsonEncode(after),
          expectedGeneration: generation);
      expect(await directory.list().toList(), isEmpty);
    });
  }
}
