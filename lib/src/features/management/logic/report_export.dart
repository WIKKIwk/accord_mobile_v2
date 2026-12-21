import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../shared/models/app_models.dart';
import 'report_data.dart';
import 'report_tables.dart';

part 'report_xlsx.dart';
part 'report_pdf.dart';

String _display(Object? v) =>
    v == null || v.toString().trim().isEmpty ? '—' : v.toString();

String _csvCell(Object? v) {
  if (v is num) return v.toString();
  if (v == null || v == '') return '';
  var text = _display(v);
  if (RegExp(r'^\s*[=+@\-\t\r]').hasMatch(text)) text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}

Uint8List _csv(ReportTable table) {
  final s = StringBuffer('\uFEFF');
  for (final row in [table.columns, ...table.body]) {
    s.write(row.map(_csvCell).join(','));
    s.write('\r\n');
  }
  return utf8.encode(s.toString());
}

String _safe(String name) {
  final result =
      name.replaceAll(RegExp(r'[^\p{L}\p{N}_-]+', unicode: true), '_');
  return String.fromCharCodes(result.runes.take(64));
}

class ReportExport {
  ReportExport(this.data, this.format, this.period, this.filters,
      {this.assets = const []});
  final ReportData data;
  final String format, period, filters;
  final List<Uint8List> assets;

  Future<List<DownloadedFile>> create() async {
    if (data.empty) return [];
    final files = <DownloadedFile>[];
    final archive = Archive();
    final stem = 'Accord_${_safe(period)}';
    Future<void> render(String? worker, {int? index}) async {
      final sheets = reportTables(
          data,
          period,
          worker == null && data.requested.isNotEmpty
              ? '$filters / ${data.requested.values.join(', ')}'
              : filters,
          worker: worker);
      final name = worker == null
          ? '${stem}_Umumiy'
          : '${stem}_${_safe(data.workers[worker]!)}';
      final prefix =
          index == null ? '' : '${index.toString().padLeft(3, '0')}_';
      late Uint8List bytes;
      late String type, ext;
      switch (format) {
        case 'Excel':
          bytes = _xlsx(sheets);
          ext = 'xlsx';
          type =
              'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
        case 'PDF':
          bytes = await _pdf(sheets, period,
              worker == null ? 'Umumiy' : data.workers[worker]!, assets);
          ext = 'pdf';
          type = 'application/pdf';
        case 'CSV':
          final csv = index == null ? Archive() : archive;
          for (final (i, t) in sheets.indexed) {
            final folder = index == null ? '' : '$prefix$name/';
            csv.addFile(ArchiveFile.bytes(
                '$folder${(i + 1).toString().padLeft(2, '0')}_${_safe(t.title)}.csv',
                _csv(t)));
          }
          if (index != null) return;
          bytes = ZipEncoder().encodeBytes(csv);
          type = 'application/zip';
          ext = 'zip';
        default:
          throw ArgumentError.value(format);
      }
      if (index != null) {
        archive.addFile(ArchiveFile.bytes('$prefix$name.$ext', bytes));
      } else {
        files.add(DownloadedFile(
            filename: '$name.$ext', contentType: type, bytes: bytes));
      }
    }

    if (data.single) {
      await render(data.requested.keys.single);
    } else {
      await render(null);
      var index = 0;
      for (final id in data.workers.keys) {
        await render(id, index: ++index);
        await Future<void>.delayed(Duration.zero);
      }
      if (index > 0) {
        files.add(DownloadedFile(
            filename: '${stem}_Ishchilar_$format.zip',
            contentType: 'application/zip',
            bytes: ZipEncoder().encodeBytes(archive)));
      }
    }
    return files;
  }
}
