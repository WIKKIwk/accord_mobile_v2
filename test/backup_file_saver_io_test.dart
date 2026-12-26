import 'dart:io';

import 'package:accord_mobile_v2/src/core/files/backup_file_saver_io.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('backup-save-');
    binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => temp.path);
  });

  tearDown(() async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    await temp.delete(recursive: true);
  });

  test('streamed archive is exact and progress is bounded', () async {
    final progress = <int>[];
    final data = List.generate(1024, (i) => i % 256);
    final saved = await saveBackupStream(
      filename: 'data.accord-backup.tar.gz',
      stream: Stream.fromIterable(data.map((byte) => [byte])),
      contentLength: data.length,
      onProgress: (done, total) => progress.add(done),
    );
    expect(await File(saved.path).readAsBytes(), data);
    expect(progress.last, data.length);
    expect(progress.length, lessThanOrEqualTo(101));
  });

  test('truncation or a late checksum error preserves an earlier good file',
      () async {
    final target = File('${temp.path}/Backups/test.dump');
    await target.create(recursive: true);
    await target.writeAsString('good');
    Stream<List<int>> failed() async* {
      yield [1, 2];
      throw StateError('checksum mismatch');
    }

    for (final stream in [
      Stream.value([1]),
      failed()
    ]) {
      await expectLater(
        saveBackupStream(
            stream: stream, filename: 'test.dump', contentLength: 2),
        throwsStateError,
      );
      expect(await target.readAsString(), 'good');
      expect(await File('${target.path}.part').exists(), isFalse);
    }
  });
}
