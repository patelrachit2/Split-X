import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart' as pdf_core;
import 'package:pdf/widgets.dart' as pw;

import 'pdf_download_stub.dart'
if (dart.library.html) 'pdf_download_web.dart'
as pdf_download;

const _green = pdf_core.PdfColor.fromInt(0xFF006044);
const _lightGreen = pdf_core.PdfColor.fromInt(0xFFEAF7F1);
const _muted = pdf_core.PdfColor.fromInt(0xFF64736D);
const _border = pdf_core.PdfColor.fromInt(0xFFD7E6DF);

Future<bool> downloadGroupTransactionPdf({
  required String groupName,
  required Map<String, dynamic> data,
}) async {
  final pdf = pw.Document();
  final expenses = _mapList(data['expenses']);
  final settlements = _mapList(data['settlements']);
  final memberNames = _memberNames(data);
  final total = expenses.fold<double>(
    0,
        (sum, item) => sum + _number(item['amount']),
  );
  final generatedDate = _formatDate(DateTime.now().toIso8601String());

  pdf.addPage(
    pw.MultiPage(
      pageFormat: pdf_core.PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(34, 34, 34, 42),
      footer: (context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(top: 14),
        child: pw.Text(
          'SplitX  |  Page ${context.pageNumber} of ${context.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
      ),
      build: (context) {
        final content = <pw.Widget>[
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: const pw.BoxDecoration(
              color: _green,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        _cleanText(groupName, fallback: 'Group'),
                        style: pw.TextStyle(
                          fontSize: 21,
                          fontWeight: pw.FontWeight.bold,
                          color: pdf_core.PdfColors.white,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Transaction history',
                        style: const pw.TextStyle(
                          fontSize: 11,
                          color: pdf_core.PdfColor.fromInt(0xFFD9EEE5),
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 14),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'TOTAL EXPENSES',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: pdf_core.PdfColor.fromInt(0xFFD9EEE5),
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      _money(total),
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: pdf_core.PdfColors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Generated $generatedDate  |  ${expenses.length} ${expenses.length == 1 ? 'expense' : 'expenses'}  |  ${settlements.length} ${settlements.length == 1 ? 'settlement' : 'settlements'}',
            style: const pw.TextStyle(fontSize: 9, color: _muted),
          ),
          pw.SizedBox(height: 22),
        ];

        if (expenses.isNotEmpty) {
          content.add(_sectionTitle('Expenses'));
          content.add(pw.SizedBox(height: 9));
          for (final expense in expenses) {
            content.add(_expenseCard(expense));
            content.add(pw.SizedBox(height: 9));
          }
        }

        if (settlements.isNotEmpty) {
          content.add(pw.SizedBox(height: 12));
          content.add(_sectionTitle('Settlements'));
          content.add(pw.SizedBox(height: 9));
          for (final settlement in settlements) {
            content.add(_settlementCard(settlement, memberNames));
            content.add(pw.SizedBox(height: 9));
          }
        }

        if (expenses.isEmpty && settlements.isEmpty) {
          content.add(
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(20),
              decoration: const pw.BoxDecoration(
                color: _lightGreen,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
              ),
              child: pw.Text(
                'No transactions found for this group.',
                style: const pw.TextStyle(fontSize: 11, color: _muted),
              ),
            ),
          );
        }
        return content;
      },
    ),
  );

  final bytes = Uint8List.fromList(
    await pdf.save().timeout(
      const Duration(seconds: 45),
      onTimeout: () => throw TimeoutException(
        'PDF generation took too long. Please try again.',
      ),
    ),
  );
  final safeGroupName = groupName
      .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final fileName =
      '${safeGroupName.isEmpty ? 'SplitX' : safeGroupName}_transactions.pdf';
  return pdf_download.savePdf(bytes, fileName).timeout(
    const Duration(seconds: 30),
    onTimeout: () => throw TimeoutException(
      'Saving the PDF took too long. Please try again.',
    ),
  );
}

pw.Widget _sectionTitle(String title) => pw.Row(
  children: [
    pw.Container(
      width: 4,
      height: 16,
      decoration: const pw.BoxDecoration(
        color: _green,
        borderRadius: pw.BorderRadius.all(pw.Radius.circular(2)),
      ),
    ),
    pw.SizedBox(width: 8),
    pw.Text(
      title,
      style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
    ),
  ],
);

pw.Widget _expenseCard(Map<String, dynamic> expense) {
  final title = _cleanText(expense['title'], fallback: 'Expense');
  final category = _cleanText(expense['category'], fallback: 'Other');
  final paidBy = _cleanText(
    expense['payerName'] ?? expense['paidByName'] ?? expense['paidBy'],
    fallback: 'Member',
  );
  final note = _cleanText(expense['note']);
  final date = _formatDate(expense['createdAt']?.toString() ?? '');
  final receipts = <String>{
    ..._receiptList(expense['receiptUrls']),
    ..._receiptList(expense['receiptUrl']),
  }.toList();
  final imageReceipts = <pw.Widget>[];
  final receiptLinks = <pw.Widget>[];

  for (var i = 0; i < receipts.length; i++) {
    final receipt = receipts[i];
    if (receipt.startsWith('data:image/')) {
      try {
        final imageData = base64Decode(receipt.split(',').last);
        imageReceipts.add(
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 7, right: 7),
            child: pw.Image(
              pw.MemoryImage(imageData),
              width: 150,
              height: 120,
              fit: pw.BoxFit.contain,
            ),
          ),
        );
      } catch (_) {
        receiptLinks.add(_receiptLabel('Receipt ${i + 1} unavailable'));
      }
    } else if (Uri.tryParse(receipt)?.hasAbsolutePath == true &&
        (receipt.startsWith('https://') || receipt.startsWith('http://'))) {
      receiptLinks.add(
        pw.UrlLink(
          destination: receipt,
          child: _receiptLabel('Open receipt ${i + 1}'),
        ),
      );
    }
  }

  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(13),
    decoration: pw.BoxDecoration(
      color: pdf_core.PdfColors.white,
      border: pw.Border.all(color: _border, width: 0.8),
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Text(
              _money(_number(expense['amount'])),
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: _green,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        _detailRow('Category', category),
        _detailRow('Paid by', paidBy),
        if (date.isNotEmpty) _detailRow('Date', date),
        if (note.isNotEmpty) _detailRow('Note', note),
        if (receipts.isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Text(
            'Receipts (${receipts.length})',
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          if (receiptLinks.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 3),
              child: pw.Wrap(spacing: 8, runSpacing: 4, children: receiptLinks),
            ),
          if (imageReceipts.isNotEmpty)
            pw.Wrap(spacing: 4, runSpacing: 4, children: imageReceipts),
        ],
      ],
    ),
  );
}

pw.Widget _settlementCard(
    Map<String, dynamic> settlement,
    Map<String, String> memberNames,
    ) {
  final fromId = (settlement['fromUserId'] ?? settlement['from'] ?? '')
      .toString();
  final toId = (settlement['toUserId'] ?? settlement['to'] ?? '').toString();
  final fromName = _memberName(fromId, memberNames);
  final toName = _memberName(toId, memberNames);
  final date = _formatDate(settlement['createdAt']?.toString() ?? '');
  final note = _cleanText(settlement['note']);
  final method = _cleanText(settlement['paymentMethod']);
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      color: _lightGreen,
      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(9)),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              '$fromName paid $toName',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              _money(_number(settlement['amount'])),
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: _green,
              ),
            ),
          ],
        ),
        if (date.isNotEmpty) ...[
          pw.SizedBox(height: 4),
          _detailRow('Date', date),
        ],
        if (method.isNotEmpty) _detailRow('Payment method', method),
        if (note.isNotEmpty) _detailRow('Note', note),
      ],
    ),
  );
}

pw.Widget _detailRow(String label, String value) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 3),
  child: pw.RichText(
    text: pw.TextSpan(
      children: [
        pw.TextSpan(
          text: '$label: ',
          style: pw.TextStyle(fontSize: 9, color: _muted),
        ),
        pw.TextSpan(text: value, style: const pw.TextStyle(fontSize: 9)),
      ],
    ),
  ),
);

pw.Widget _receiptLabel(String text) => pw.Container(
  padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 5),
  decoration: const pw.BoxDecoration(
    color: _lightGreen,
    borderRadius: pw.BorderRadius.all(pw.Radius.circular(5)),
  ),
  child: pw.Text(
    text,
    style: pw.TextStyle(
      fontSize: 9,
      color: _green,
      decoration: pw.TextDecoration.underline,
    ),
  ),
);

List<Map<String, dynamic>> _mapList(dynamic value) {
  if (value is! List) return <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

Map<String, String> _memberNames(Map<String, dynamic> data) {
  final result = <String, String>{};
  final group = data['group'];
  final members = data['members'] ?? (group is Map ? group['members'] : null);
  if (members is! List) return result;
  for (final value in members.whereType<Map>()) {
    final member = Map<String, dynamic>.from(value);
    final id = (member['id'] ?? member['userId'] ?? member['_id'] ?? '')
        .toString()
        .trim();
    final name = _cleanText(
      member['name'] ?? member['displayName'] ?? member['email'],
      fallback: 'Member',
    );
    if (id.isNotEmpty) result[id] = name;
  }
  return result;
}

String _memberName(String id, Map<String, String> names) {
  if (id.isEmpty) return 'Member';
  final knownName = names[id];
  if (knownName != null) return knownName;
  final looksLikeId = id.length > 30 && RegExp(r'^[a-zA-Z0-9-]+$').hasMatch(id);
  return looksLikeId ? 'Member' : id;
}

List<String> _receiptList(dynamic value) {
  if (value == null) return <String>[];
  if (value is List) {
    return value
        .map((item) => item?.toString().trim() ?? '')
        .where((item) => item.isNotEmpty)
        .toList();
  }
  final text = value.toString().trim();
  if (text.isEmpty) return <String>[];
  if (text.startsWith('[')) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is List) return _receiptList(decoded);
    } catch (_) {
      // Treat malformed JSON as a single receipt value below.
    }
  }
  return <String>[text];
}

String _money(double value) => 'INR ${value.toStringAsFixed(2)}';

double _number(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

String _cleanText(dynamic value, {String fallback = ''}) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

String _formatDate(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return '';
  final date = parsed.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'AM' : 'PM';
  return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]} ${date.year}, $hour:$minute $period';
}
