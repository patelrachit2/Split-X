import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import 'services/splitx_repository.dart';
import 'utils/pdf_download_stub.dart'
if (dart.library.html) 'utils/pdf_download_web.dart' as pdfDownload;

class TransactionScreen extends StatefulWidget {
  const TransactionScreen({super.key});

  @override
  State<TransactionScreen> createState() => _TransactionScreenState();
}

class _TransactionScreenState extends State<TransactionScreen> {
  final TextEditingController searchController = TextEditingController();

  List<Map<String, dynamic>> transactions = [];

  String filter = 'All';
  bool loading = true;
  bool _isDownloadingPdf = false;

  final Color green = const Color(0xFF006C4C);
  final Color background = const Color(0xFFF4FAF6);

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD TRANSACTIONS
  // ============================================================

  Future<void> _loadTransactions() async {
    try {
      final response =
      await SplitXRepository.instance.call('groups.list');

      final List<Map<String, dynamic>> groups =
      (response['groups'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      final List<Map<String, dynamic>> allTransactions = [];

      for (final group in groups) {
        final groupId = group['id']?.toString();

        if (groupId == null || groupId.isEmpty) {
          continue;
        }

        final details = await SplitXRepository.instance.call(
          'groups.get',
          {
            'groupId': groupId,
          },
        );

        // --------------------------------------------------------
        // EXPENSES
        // --------------------------------------------------------

        final expenses =
        (details['expenses'] as List? ?? []);

        for (final expense in expenses) {
          final Map<String, dynamic> transaction =
          Map<String, dynamic>.from(expense as Map);

          transaction['groupName'] =
              group['name']?.toString() ?? 'Unknown Group';

          transaction['kind'] = 'Expense';

          allTransactions.add(transaction);
        }

        // --------------------------------------------------------
        // SETTLEMENTS
        // --------------------------------------------------------

        final settlements =
        (details['settlements'] as List? ?? []);

        for (final settlement in settlements) {
          final Map<String, dynamic> transaction =
          Map<String, dynamic>.from(settlement as Map);

          transaction['groupName'] =
              group['name']?.toString() ?? 'Unknown Group';

          transaction['kind'] = 'Settlement';

          allTransactions.add(transaction);
        }
      }

      if (!mounted) return;

      setState(() {
        transactions = allTransactions;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to load transactions: $e',
          ),
        ),
      );
    } finally {
      if (!mounted) return;

      setState(() {
        loading = false;
      });
    }
  }

  // ============================================================
  // FILTERED TRANSACTIONS
  // ============================================================

  List<Map<String, dynamic>> get shownTransactions {
    final String query =
    searchController.text.trim().toLowerCase();

    return transactions.where((transaction) {
      final String searchableText = [
        transaction['title'] ?? '',
        transaction['groupName'] ?? '',
        transaction['category'] ?? '',
        transaction['note'] ?? '',
        transaction['paymentMethod'] ?? '',
        transaction['payerName'] ?? '',
      ].join(' ').toLowerCase();

      final String kind =
          transaction['kind']?.toString() ?? '';

      final bool matchesSearch =
          query.isEmpty || searchableText.contains(query);

      final bool matchesFilter =
          filter == 'All' || filter == kind;

      return matchesSearch && matchesFilter;
    }).toList();
  }

  // ============================================================
  // AMOUNT FORMAT
  // ============================================================

  String _formatAmount(dynamic value) {
    double amount = 0;

    if (value is num) {
      amount = value.toDouble();
    } else {
      amount = double.tryParse(
        value?.toString() ?? '0',
      ) ??
          0;
    }

    return '₹${amount.toStringAsFixed(2)}';
  }

  String _formatPdfAmount(dynamic value) {
    return _formatAmount(value).replaceFirst('₹', 'INR ');
  }

  // ============================================================
  // PDF DOWNLOAD
  // ============================================================

  Future<void> _downloadPdf() async {
    if (_isDownloadingPdf) return;
    setState(() => _isDownloadingPdf = true);
    try {
      final List<Map<String, dynamic>> data =
          shownTransactions;

      if (data.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No transactions available to download.',
            ),
          ),
        );

        return;
      }

      final pw.Document document = pw.Document();

      document.addPage(
        pw.MultiPage(
          margin: const pw.EdgeInsets.all(32),
          build: (context) {
            return [
              // --------------------------------------------------
              // HEADER
              // --------------------------------------------------

              pw.Text(
                'SplitX',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 4),

              pw.Text(
                'Transaction Statement',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

              pw.SizedBox(height: 6),

              pw.Text(
                'Generated transaction history',
                style: const pw.TextStyle(
                  fontSize: 10,
                ),
              ),

              pw.SizedBox(height: 20),

              // --------------------------------------------------
              // SUMMARY
              // --------------------------------------------------

              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(
                    width: 0.8,
                  ),
                  borderRadius:
                  const pw.BorderRadius.all(
                    pw.Radius.circular(6),
                  ),
                ),
                child: pw.Row(
                  mainAxisAlignment:
                  pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Total Transactions',
                      style: pw.TextStyle(
                        fontWeight:
                        pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      data.length.toString(),
                      style: pw.TextStyle(
                        fontWeight:
                        pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),

              pw.SizedBox(height: 20),

              // --------------------------------------------------
              // TRANSACTIONS
              // --------------------------------------------------

              ...data.map(
                    (transaction) {
                  final String kind =
                      transaction['kind']
                          ?.toString() ??
                          'Transaction';

                  final String title =
                      transaction['title']
                          ?.toString() ??
                          kind;

                  final String group =
                      transaction['groupName']
                          ?.toString() ??
                          '';

                  final String amount =
                  _formatPdfAmount(
                    transaction['amount'],
                  );

                  final String date =
                      transaction['createdAt']
                          ?.toString() ??
                          '';

                  final String category =
                      transaction['category']
                          ?.toString() ??
                          '';

                  final String note =
                      transaction['note']
                          ?.toString() ??
                          '';

                  final String paymentMethod =
                      transaction[
                      'paymentMethod']
                          ?.toString() ??
                          '';

                  return pw.Container(
                    width: double.infinity,
                    margin: const pw.EdgeInsets.only(
                      bottom: 12,
                    ),
                    padding:
                    const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        width: 0.8,
                      ),
                      borderRadius:
                      const pw.BorderRadius.all(
                        pw.Radius.circular(6),
                      ),
                    ),
                    child: pw.Column(
                      crossAxisAlignment:
                      pw.CrossAxisAlignment.start,
                      children: [
                        pw.Row(
                          mainAxisAlignment:
                          pw.MainAxisAlignment
                              .spaceBetween,
                          children: [
                            pw.Expanded(
                              child: pw.Text(
                                title,
                                style: pw.TextStyle(
                                  fontSize: 13,
                                  fontWeight:
                                  pw.FontWeight
                                      .bold,
                                ),
                              ),
                            ),
                            pw.Text(
                              amount,
                              style: pw.TextStyle(
                                fontSize: 13,
                                fontWeight:
                                pw.FontWeight
                                    .bold,
                              ),
                            ),
                          ],
                        ),

                        pw.SizedBox(height: 7),

                        pw.Text(
                          'Type: $kind',
                          style:
                          const pw.TextStyle(
                            fontSize: 9,
                          ),
                        ),

                        pw.Text(
                          'Group: $group',
                          style:
                          const pw.TextStyle(
                            fontSize: 9,
                          ),
                        ),

                        if (category.isNotEmpty)
                          pw.Text(
                            'Category: $category',
                            style:
                            const pw.TextStyle(
                              fontSize: 9,
                            ),
                          ),

                        if (paymentMethod.isNotEmpty)
                          pw.Text(
                            'Payment Method: '
                                '$paymentMethod',
                            style:
                            const pw.TextStyle(
                              fontSize: 9,
                            ),
                          ),

                        pw.Text(
                          'Date: $date',
                          style:
                          const pw.TextStyle(
                            fontSize: 9,
                          ),
                        ),

                        if (note.isNotEmpty) ...[
                          pw.SizedBox(height: 4),
                          pw.Text(
                            'Note: $note',
                            style:
                            const pw.TextStyle(
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ];
          },
        ),
      );

      final Uint8List bytes =
      Uint8List.fromList(
        await document.save().timeout(
          const Duration(seconds: 45),
          onTimeout: () => throw TimeoutException(
            'PDF generation took too long. Please try again.',
          ),
        ),
      );

      final savedToDownloads = await pdfDownload.savePdf(
        bytes,
        'splitx_transactions.pdf',
      ).timeout(
        const Duration(seconds: 35),
        onTimeout: () => throw TimeoutException(
          'Saving the PDF took too long. Please try again.',
        ),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            savedToDownloads
                ? 'Transaction PDF downloaded successfully.'
                : 'PDF is ready. Save it from the share options.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'PDF download failed: $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isDownloadingPdf = false);
    }
  }

  // ============================================================
  // FILTER CHIP
  // ============================================================

  Widget _filterChip(String value) {
    final bool selected = filter == value;

    return Padding(
      padding: const EdgeInsets.only(
        right: 8,
      ),
      child: ChoiceChip(
        label: Text(value),
        selected: selected,
        selectedColor: green,
        labelStyle: TextStyle(
          color:
          selected ? Colors.white : Colors.black87,
          fontWeight: FontWeight.w600,
        ),
        onSelected: (_) {
          setState(() {
            filter = value;
          });
        },
      ),
    );
  }

  // ============================================================
  // TRANSACTION CARD
  // ============================================================

  Widget _transactionCard(
      Map<String, dynamic> transaction,
      ) {
    final String kind =
        transaction['kind']?.toString() ??
            'Transaction';

    final bool isSettlement =
        kind == 'Settlement';

    final String title =
        transaction['title']?.toString() ??
            'Settlement';

    final String group =
        transaction['groupName']?.toString() ??
            '';

    final String date =
        transaction['createdAt']?.toString() ??
            '';

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(
        bottom: 10,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        leading: CircleAvatar(
          radius: 24,
          backgroundColor:
          const Color(0xFFE2F7ED),
          child: Icon(
            isSettlement
                ? Icons.swap_horiz
                : Icons.receipt_long,
            color: green,
          ),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(
            top: 4,
          ),
          child: Text(
            '$group\n$date',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
        ),
        isThreeLine: true,
        trailing: Text(
          _formatAmount(
            transaction['amount'],
          ),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: green,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,

      // --------------------------------------------------------
      // APP BAR
      // --------------------------------------------------------

      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,

        title: const Text(
          'Transactions',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: Colors.black,
          ),
        ),

        actions: [
          IconButton(
            tooltip: 'Download PDF',
            onPressed:
            shownTransactions.isEmpty || _isDownloadingPdf
                ? null
                : _downloadPdf,
            icon: _isDownloadingPdf
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
          ),
        ],
      ),

      // --------------------------------------------------------
      // BODY
      // --------------------------------------------------------

      body: loading
          ? const Center(
        child: CircularProgressIndicator(),
      )
          : Column(
        children: [
          // ------------------------------------------------
          // SEARCH
          // ------------------------------------------------

          Padding(
            padding:
            const EdgeInsets.fromLTRB(
              16,
              10,
              16,
              8,
            ),
            child: TextField(
              controller:
              searchController,
              onChanged: (_) {
                setState(() {});
              },
              decoration:
              InputDecoration(
                prefixIcon:
                const Icon(
                  Icons.search,
                ),
                hintText:
                'Search transactions',
                filled: true,
                fillColor:
                Colors.white,
                border:
                OutlineInputBorder(
                  borderRadius:
                  BorderRadius.circular(
                    14,
                  ),
                  borderSide:
                  BorderSide.none,
                ),
              ),
            ),
          ),

          // ------------------------------------------------
          // FILTERS
          // ------------------------------------------------

          SingleChildScrollView(
            scrollDirection:
            Axis.horizontal,
            padding:
            const EdgeInsets.symmetric(
              horizontal: 16,
            ),
            child: Row(
              children: [
                _filterChip('All'),
                _filterChip('Expense'),
                _filterChip('Settlement'),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // ------------------------------------------------
          // TRANSACTION LIST
          // ------------------------------------------------

          Expanded(
            child:
            shownTransactions.isEmpty
                ? const Center(
              child: Text(
                'No transactions found',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            )
                : ListView.builder(
              padding:
              const EdgeInsets
                  .all(16),
              itemCount:
              shownTransactions
                  .length,
              itemBuilder:
                  (context, index) {
                return _transactionCard(
                  shownTransactions[
                  index],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
