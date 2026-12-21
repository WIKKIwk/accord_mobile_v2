part of 'report_export.dart';

Future<Uint8List> _pdf(List<ReportTable> tables, String period, String person,
    List<Uint8List> assets) async {
  final regular = pw.Font.ttf(ByteData.sublistView(assets[0]));
  final bold = pw.Font.ttf(ByteData.sublistView(assets[1]));
  final arabic = pw.Font.ttf(ByteData.sublistView(assets[2]));
  final logo = pw.MemoryImage(assets[3]);
  final doc = pw.Document(
      title: 'Accord • Ishlab chiqarish • $period',
      theme: pw.ThemeData.withFont(
          base: regular, bold: bold, fontFallback: [arabic]));
  const navy = PdfColor.fromInt(0xff123450);
  const jade = PdfColor.fromInt(0xff007d78);
  const light = PdfColor.fromInt(0xffeef5f7);
  for (final (i, t) in tables.indexed) {
    // Keep the order and a line number on every horizontal continuation.
    final width = t.columns.length <= 11 ? t.columns.length : 10;
    for (var offset = 1; offset < t.columns.length; offset += width - 1) {
      final indexes = [
        0,
        for (var k = offset;
            k < offset + width - 1 && k < t.columns.length;
            k++)
          k
      ];
      final band = offset == 1 ? '' : '   /   Davomi';
      final columns = ['№', for (final k in indexes) t.columns[k]];
      final body = <List<String>>[];
      for (final (n, row) in t.body.indexed) {
        final cells = [
          for (final k in indexes)
            _display(row[k]).replaceAll(RegExp(r'\s+'), ' ')
        ];
        // Bound row height even for dense QR strings and long correction logs.
        const chunk = 160;
        final chars = cells.map((c) => c.runes.toList()).toList();
        for (var start = 0;
            chars.any((x) => x.length > start);
            start += chunk) {
          body.add([
            '${n + 1}',
            for (final c in chars)
              String.fromCharCodes(c.skip(start).take(chunk))
                  .replaceAllMapped(RegExp(r'\S{13}'), (m) => '${m[0]} ')
          ]);
        }
      }
      doc.addPage(pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(26),
          maxPages: body.length + 10,
          header: (ctx) => pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 12),
              padding: const pw.EdgeInsets.only(bottom: 9),
              decoration: const pw.BoxDecoration(
                  border:
                      pw.Border(bottom: pw.BorderSide(color: jade, width: 2))),
              child: pw.Row(children: [
                pw.Image(logo, width: 90, height: 26, fit: pw.BoxFit.contain),
                pw.SizedBox(width: 16),
                pw.Expanded(
                    child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                      pw.Text(
                          '${(i + 1).toString().padLeft(2, '0')}    ${t.title}$band',
                          style: pw.TextStyle(
                              font: bold, fontSize: 15, color: navy)),
                      pw.Text('Ishlab chiqarish   /   $person',
                          style: const pw.TextStyle(fontSize: 9, color: jade)),
                    ])),
                pw.Text(period,
                    style: pw.TextStyle(font: bold, fontSize: 10, color: navy))
              ])),
          footer: (ctx) => pw.Container(
              margin: const pw.EdgeInsets.only(top: 10),
              child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('ACCORD    /    Toshkent    /    UTC+5',
                        style: const pw.TextStyle(fontSize: 8, color: jade)),
                    pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}',
                        style: const pw.TextStyle(fontSize: 8, color: navy))
                  ])),
          build: (ctx) => [
                if (body.isEmpty)
                  pw.Text('Bu bo‘limda ma’lumot yo‘q.',
                      style: const pw.TextStyle(fontSize: 10, color: navy))
                else
                  pw.TableHelper.fromTextArray(
                      headers: columns,
                      data: body,
                      border: null,
                      headerDecoration: const pw.BoxDecoration(color: navy),
                      oddRowDecoration: const pw.BoxDecoration(color: light),
                      columnWidths: {0: const pw.FixedColumnWidth(32)},
                      defaultColumnWidth: const pw.FlexColumnWidth(),
                      cellPadding: const pw.EdgeInsets.symmetric(
                          horizontal: 4, vertical: 5),
                      cellAlignment: pw.Alignment.centerLeft,
                      headerAlignment: pw.Alignment.centerLeft,
                      headerStyle: pw.TextStyle(
                          font: bold,
                          fontSize: i == 0 ? 10 : 8,
                          color: PdfColors.white),
                      cellStyle: pw.TextStyle(
                          fontSize: i == 0 ? 10 : 7.5, color: navy))
              ]));
      if (t.body.isEmpty) break;
    }
  }
  return doc.save();
}
