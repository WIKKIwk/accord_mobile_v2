part of 'report_export.dart';

// Inline strings keep identifiers literal, including leading zeroes and '='.
String _xml(Object? value) => const HtmlEscape().convert(
    _display(value).replaceAll(RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f]'), ''));

String _col(int i) {
  var label = '';
  for (var n = i + 1; n > 0; n = (n - 1) ~/ 26) {
    label = String.fromCharCode(65 + (n - 1) % 26) + label;
  }
  return label;
}

// Values are already local wall times. Only convert explicit time columns,
// so a date-shaped barcode or product code stays literal.
const _dates = {
  'Sana',
  'Yaratilgan',
  'Ishlab chiqarildi',
  'Yopildi',
  'Boshlanish',
  'Tugash',
  'Vaqt',
  'Asl vaqt',
  'Boshlandi',
  'Yangilandi',
  'Biriktirildi',
  'Qaytarildi',
  'Birinchi rulon tugadi',
  'Oxirgi rulon tugadi'
};
final _epoch = DateTime.utc(1899, 12, 30);

Uint8List _xlsx(List<ReportTable> tables) {
  final zip = Archive();
  void add(String file, String xml) => zip.addFile(ArchiveFile.bytes(
      file,
      utf8.encode(
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>$xml')));
  const main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  const rel =
      'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const pkg = 'http://schemas.openxmlformats.org/package/2006/relationships';
  const type = 'application/vnd.openxmlformats-officedocument.spreadsheetml';
  final types = StringBuffer(
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="$type.sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="$type.styles+xml"/>');
  add('_rels/.rels',
      '<Relationships xmlns="$pkg"><Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>');
  final book = StringBuffer('<workbook xmlns="$main" xmlns:r="$rel"><sheets>');
  final links = StringBuffer(
      '<Relationships xmlns="$pkg"><Relationship Id="style" Type="$rel/styles" Target="styles.xml"/>');
  add('xl/styles.xml', '''<styleSheet xmlns="$main">
    <numFmts count="2"><numFmt numFmtId="164" formatCode="yyyy-mm-dd"/><numFmt numFmtId="165" formatCode="yyyy-mm-dd hh:mm:ss"/></numFmts>
    <fonts count="3"><font><sz val="10"/><color rgb="FF16344A"/><name val="Calibri"/></font>
    <font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>
    <font><b/><sz val="15"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font></fonts>
    <fills count="5"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FF123450"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FF007D78"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFF0F6F9"/></patternFill></fill></fills>
    <borders count="1"><border/></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
    <cellXfs count="8">
    ${[
    (0, 0),
    (2, 2),
    (1, 3),
    (0, 4)
  ].map((x) => '<xf numFmtId="0" fontId="${x.$1}" fillId="${x.$2}" borderId="0" xfId="0" applyFill="1" applyFont="1" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf>').join()}
    ${[
    for (final format in [164, 165])
      for (final fill in [0, 4])
        '<xf numFmtId="$format" fontId="0" fillId="$fill" borderId="0" xfId="0" applyNumberFormat="1" applyFill="1"/>'
  ].join()}
    </cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>''');
  for (final (i, table) in tables.indexed) {
    final n = i + 1, title = _xml(table.title);
    final path = 'worksheets/sheet$n.xml';
    types.write(
        '<Override PartName="/xl/$path" ContentType="$type.worksheet+xml"/>');
    links.write(
        '<Relationship Id="rId$n" Type="$rel/worksheet" Target="$path"/>');
    book.write('<sheet name="$title" sheetId="$n" r:id="rId$n"/>');
    final end = _col(table.columns.length - 1);
    final last = table.body.length + 2;
    final sheet = StringBuffer(
        '<worksheet xmlns="$main"><sheetViews><sheetView workbookViewId="0" showGridLines="0"><pane xSplit="1" ySplit="2" topLeftCell="B3" activePane="bottomRight" state="frozen"/></sheetView></sheetViews><cols>');
    for (final (c, col) in table.columns.indexed) {
      var width = col.length + 4;
      for (final row in table.body.take(150)) {
        final len = _display(row[c]).length + 3;
        if (len > width) width = len;
      }
      sheet.write(
          '<col min="${c + 1}" max="${c + 1}" width="${width.clamp(n == 1 ? 32 : 15, 54)}" customWidth="1"/>');
    }
    sheet.write(
        '</cols><sheetData><row r="1" ht="34" customHeight="1"><c r="A1" s="1" t="inlineStr"><is><t>  ACCORD    /    $title</t></is></c></row>');
    var r = 2;
    for (final row in [table.columns, ...table.body]) {
      final style = r == 2
          ? 2
          : r.isEven
              ? 3
              : 0;
      sheet.write('<row r="$r"${r == 2 ? ' ht="29" customHeight="1"' : ''}>');
      for (final (j, v) in row.indexed) {
        if (v == null || v == '') continue;
        final ref = '${_col(j)}$r';
        if (r > 2 && v is String && _dates.contains(table.columns[j])) {
          final date =
              DateTime.parse(v.length == 10 ? '${v}T00:00:00Z' : '${v}Z');
          final serial =
              date.difference(_epoch).inSeconds / Duration.secondsPerDay;
          final xf = (v.length == 10 ? 4 : 6) + (r.isEven ? 1 : 0);
          sheet.write('<c r="$ref" s="$xf"><v>$serial</v></c>');
          continue;
        }
        sheet.write(v is num
            ? '<c r="$ref" s="$style"><v>$v</v></c>'
            : '<c r="$ref" s="$style" t="inlineStr"><is><t xml:space="preserve">${_xml(v)}</t></is></c>');
      }
      sheet.write('</row>');
      r++;
    }
    sheet.write(
        '</sheetData><autoFilter ref="A2:$end$last"/><mergeCells count="1"><mergeCell ref="A1:${end}1"/></mergeCells>');
    final metric = table.columns.indexOf('Metr');
    if ((n == 4 || n == 5) && last > 2 && metric >= 0) {
      final col = _col(metric);
      sheet.write(
          '<conditionalFormatting sqref="${col}3:$col$last"><cfRule type="dataBar" priority="1"><dataBar><cfvo type="min"/><cfvo type="max"/><color rgb="FF5AC8BC"/></dataBar></cfRule></conditionalFormatting>');
    }
    sheet.write(
        '<pageSetup orientation="landscape" fitToWidth="1" fitToHeight="0"/></worksheet>');
    add('xl/$path', sheet.toString());
  }
  add('[Content_Types].xml', '$types</Types>');
  add('xl/workbook.xml', '$book</sheets></workbook>');
  add('xl/_rels/workbook.xml.rels', '$links</Relationships>');
  return ZipEncoder().encodeBytes(zip);
}
