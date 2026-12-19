part of 'production_snapshot_store.dart';

// Never recover an older authorization scope from a damaged journal tail.
String _queueBoundary(Map value) {
  final snapshot = value['snapshot'];
  if (snapshot is Map) {
    return jsonEncode(
        [snapshot['epoch'], snapshot['scope'], snapshot['projection']]);
  }
  final windows = value['windows'];
  return jsonEncode([
    if (windows is List)
      for (final window in windows.whereType<Map>())
        if (window['pages'] is List)
          for (final page in (window['pages'] as List).whereType<Map>())
            [page['epoch'], page['scope']],
  ]);
}

// Preserve the exact Accord wire object, including optional server extensions.
// A separator count keeps block boundaries stable across variable-length
// status replacements. Blocks are opaque strings, never decoded separately.
(String, List<String>) _queueBlocks(String document) {
  final value = jsonDecode(document);
  if (value is! Map) {
    throw const FormatException('Invalid queue snapshot');
  }
  final blocks = <String>[];
  var start = 0;
  var commas = 0;
  for (var i = 0; i < document.length; i++) {
    final code = document.codeUnitAt(i);
    if (code == 44) commas++;
    if (commas < 64 && i - start < 4095) continue;
    if (code >= 0xd800 && code <= 0xdbff) continue;
    blocks.add(document.substring(start, i + 1));
    start = i + 1;
    commas = 0;
  }
  if (start < document.length) blocks.add(document.substring(start));
  return (_queueBoundary(value), blocks);
}

class _QueueJournal implements AppendSnapshotStore {
  _QueueJournal(this.owner, this.id, this.backend) {
    cache = ViewCache(this,
        scope: id, maxAge: owner.maxAge, maxBytes: owner.maxEntryBytes);
  }

  final ProductionSnapshotStore owner;
  final String id;
  final ProductionJournalBackend backend;
  late final ViewCache cache;
  static final _uri = Uri(scheme: 'accord', host: 'production', path: '/queue');
  DeltaView? _view;
  String? _boundary;
  Uint8List? _input;

  Future<Map<String, dynamic>?> restore(Uint8List bytes) async {
    _input = bytes;
    try {
      final view = _view = await cache.load(_uri);
      if (view == null) return null;
      final text = view.rows.map((row) => row['block'] as String).join();
      if (utf8.encode(text).length > owner.maxEntryBytes) return null;
      final value = text.length >= _backgroundCodecThreshold
          ? await compute(_decodeQueueDocument, text)
          : _decodeQueueDocument(text);
      _boundary = _queueBoundary(value);
      return value;
    } finally {
      _input = null;
    }
  }

  Future<void> save(String text) async {
    final (boundary, blocks) = text.length >= _backgroundCodecThreshold
        ? await compute(_queueBlocks, text)
        : _queueBlocks(text);
    final previous = _boundary == boundary ? _view : null;
    // This cursor belongs to the local storage layout. The server cursor,
    // authorization scope and page metadata stay inside the original wire.
    final DeltaView next;
    if (previous == null || previous.rows.length != blocks.length) {
      next = DeltaView.decode(jsonEncode({
        'v': 1,
        'cursor': {
          'epoch': [0, 0, 0, 0],
          'rev': 1
        },
        'rows': [
          for (var i = 0; i < blocks.length; i++)
            {'id': '$i', 'block': blocks[i]}
        ],
      }));
    } else {
      final changed = {
        for (var i = 0; i < blocks.length; i++)
          if (previous.rows[i]['block'] != blocks[i])
            '$i': {'block': blocks[i]},
      };
      next = changed.isEmpty
          ? previous
          : DeltaView.decode(
              jsonEncode({
                'v': 1,
                'base': previous.revision,
                'cursor': {...previous.cursor, 'rev': previous.revision + 1},
                'changes': [
                  {'set': changed}
                ],
              }),
              previous: previous);
    }
    await cache.save(_uri, next);
    _view = next;
    _boundary = boundary;
  }

  // The parent serializes all operations. One journal owns one already
  // hashed (account, server, permission, window) file and no sibling keys.
  @override
  Future<String?> read(String key) async => utf8.decode(_input!);

  @override
  Future<void> write(String key, String value) async {
    final bytes = utf8.encode(value);
    await owner._trim(incomingId: id, incomingBytes: bytes.length);
    await backend.write(id, bytes,
        savedAtMs: owner._now().millisecondsSinceEpoch);
  }

  @override
  Future<void> append(String key, String value, int expectedBytes) async {
    final bytes = utf8.encode(value);
    await owner._trim(
        incomingId: id, incomingBytes: expectedBytes + bytes.length);
    await backend.append(id, bytes,
        expectedBytes: expectedBytes,
        savedAtMs: owner._now().millisecondsSinceEpoch);
  }

  @override
  Future<void> remove(String key) => owner._drop(id);
}

Map<String, dynamic> _decodeQueueDocument(String text) =>
    jsonDecode(text) as Map<String, dynamic>;
