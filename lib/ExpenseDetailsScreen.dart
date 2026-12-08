import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:splitx/models/expense_models.dart';
import 'package:splitx/services/splitx_repository.dart';

// ============================================================
// EXPENSE DETAILS SCREEN
// ============================================================

class ExpenseDetailsScreen extends StatefulWidget {
  final ExpenseData expense;

  /// Parent screen can persist these values in its database/state.
  final Future<void> Function({
  required String title,
  required double amount,
  required String category,
  required String payer,
  required String? note,
  required List<XFile> receipts,
  })?
  onSave;

  const ExpenseDetailsScreen({super.key, required this.expense, this.onSave});

  @override
  State<ExpenseDetailsScreen> createState() => _ExpenseDetailsScreenState();
}

class _ExpenseDetailsScreenState extends State<ExpenseDetailsScreen> {
  late String _title;
  late double _amount;
  late String _category;
  late String _payer;
  late String? _note;
  late List<XFile> _receipts;
  late List<String> _receiptUrls;
  late List<String> _savedReceiptData;
  final Map<String, String> _receiptImageCache = <String, String>{};
  late List<ExpenseMember> _members;
  late double _savedAmount;
  bool _savingChanges = false;

  @override
  void initState() {
    super.initState();
    _title = widget.expense.title;
    _amount = widget.expense.amount;
    _category = widget.expense.category;
    _payer = widget.expense.payer;
    _note = widget.expense.note;
    _receipts = List<XFile>.from(widget.expense.receipts);
    _receiptUrls = List<String>.from(widget.expense.receiptUrls);
    _savedReceiptData = List<String>.from(widget.expense.localReceiptBase64);
    _members = List<ExpenseMember>.from(widget.expense.members);
    _savedAmount = widget.expense.amount;
    _loadSavedReceipts();
  }

  String get _receiptStorageKey =>
      'splitx_local_receipts_${widget.expense.expenseId.trim()}';
  String get _receiptCacheKey =>
      'splitx_receipt_image_cache_${widget.expense.expenseId.trim()}';

  Future<void> _loadSavedReceipts() async {
    if (widget.expense.expenseId.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_receiptStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List && mounted) {
          setState(
                () => _savedReceiptData = decoded
                .map((value) => value.toString())
                .toList(),
          );
        }
      }

      final cached = prefs.getString(_receiptCacheKey);
      if (cached != null && cached.isNotEmpty) {
        final decodedCache = jsonDecode(cached);
        if (decodedCache is Map) {
          _receiptImageCache.addAll(
            decodedCache.map(
                  (key, value) => MapEntry(key.toString(), value.toString()),
            ),
          );
        }
      }

      // Older receipts may only have a Drive URL saved. Fetch their bytes
      // through the app API so Flutter Web does not depend on Drive CORS.
      for (final url in _receiptUrls) {
        if (_receiptImageCache.containsKey(url) ||
            !url.contains('drive.google.com')) {
          continue;
        }
        try {
          final response = await SplitXRepository.instance.call(
            'expenses.receiptDownload',
            {'expenseId': widget.expense.expenseId.trim(), 'receiptUrl': url},
          );
          final base64 = response['base64']?.toString() ?? '';
          if (base64.isNotEmpty) _receiptImageCache[url] = base64;
        } catch (_) {
          // Keep trying the direct image URL if the receipt proxy is unavailable.
        }
      }
      if (mounted && _receiptImageCache.isNotEmpty) {
        setState(() {});
        try {
          await prefs.setString(
            _receiptCacheKey,
            jsonEncode(_receiptImageCache),
          );
        } catch (_) {
          // The preview remains available in memory if browser storage is full.
        }
      }
    } catch (_) {
      // Keep any receipt images already passed by the caller.
    }
  }

  String _receiptMimeType(String fileName) {
    final name = fileName.toLowerCase();
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    if (name.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  List<Map<String, dynamic>> _updatedSplits() {
    final members = _members;
    if (members.isEmpty || members.any((m) => m.userId.trim().isEmpty)) {
      return <Map<String, dynamic>>[];
    }

    final totalCents = (_amount * 100).round();
    final baseCents = totalCents ~/ members.length;
    final remainder = totalCents % members.length;

    return List.generate(members.length, (index) {
      final member = members[index];
      final cents = baseCents + (index < remainder ? 1 : 0);
      return {
        'userId': member.userId,
        'email': member.email,
        'amount': cents / 100.0,
        'weight': 1,
      };
    });
  }

  Future<void> _persistChanges() async {
    if (_savingChanges) return;

    final expenseId = widget.expense.expenseId.trim();
    if (expenseId.isEmpty) {
      if (widget.onSave != null) {
        await widget.onSave!(
          title: _title,
          amount: _amount,
          category: _category,
          payer: _payer,
          note: _note,
          receipts: List<XFile>.from(_receipts),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Expense ID is missing, so changes cannot be saved to the server.',
            ),
          ),
        );
      }
      return;
    }

    setState(() => _savingChanges = true);
    try {
      final newUrls = <String>[];
      final uploadedImageCache = <String, String>{};

      for (final file in _receipts) {
        final bytes = await file.readAsBytes();
        final uploadResponse = await SplitXRepository.instance
            .call('expenses.receiptUpload', {
          'expenseId': expenseId,
          if (widget.expense.groupId.isNotEmpty)
            'groupId': widget.expense.groupId,
          'fileName': file.name,
          'mimeType': _receiptMimeType(file.name),
          'base64': base64Encode(bytes),
        });
        final url = uploadResponse['receiptUrl']?.toString() ?? '';
        if (url.isEmpty) {
          throw Exception('Receipt upload did not return a URL.');
        }
        newUrls.add(url);
        uploadedImageCache[url] = base64Encode(bytes);
      }

      for (final encodedImage in _savedReceiptData) {
        final uploadResponse = await SplitXRepository.instance
            .call('expenses.receiptUpload', {
          'expenseId': expenseId,
          if (widget.expense.groupId.isNotEmpty)
            'groupId': widget.expense.groupId,
          'fileName': 'receipt-${newUrls.length + 1}.jpg',
          'mimeType': 'image/jpeg',
          'base64': encodedImage,
        });
        final url = uploadResponse['receiptUrl']?.toString() ?? '';
        if (url.isEmpty)
          throw Exception('Receipt upload did not return a URL.');
        newUrls.add(url);
        uploadedImageCache[url] = encodedImage;
      }

      final allUrls = <String>[..._receiptUrls, ...newUrls];
      final payload = <String, dynamic>{
        'expenseId': expenseId,
        'title': _title,
        'amount': _amount,
        'category': _category,
        // Backend expects a member user ID, not the payer display name.
        'paidBy': widget.expense.paidByUserId,
        'note': _note ?? '',
        'receiptUrl': allUrls.isEmpty
            ? ''
            : (allUrls.length == 1 ? allUrls.first : jsonEncode(allUrls)),
      };

      // Re-split only when the amount changed and the split is Equal,
      // so custom splits are never overwritten by accident.
      final bool amountChanged = (_amount - _savedAmount).abs() > 0.0001;
      final bool isEqualSplit =
          widget.expense.splitMode.toLowerCase() == 'equal';
      final splits = (amountChanged && isEqualSplit)
          ? _updatedSplits()
          : <Map<String, dynamic>>[];
      if (splits.isNotEmpty) {
        payload['splits'] = splits;
      }

      await SplitXRepository.instance.call('expenses.update', payload);

      if (!mounted) return;
      setState(() {
        _receiptUrls = allUrls;
        _receiptImageCache.addAll(uploadedImageCache);
        _receipts.clear();
        _savedReceiptData.clear();
        _savedAmount = _amount;
        if (splits.isNotEmpty) {
          _members = List.generate(_members.length, (i) {
            final m = _members[i];
            return ExpenseMember(
              name: m.name,
              amount: (splits[i]['amount'] as num).toDouble(),
              userId: m.userId,
              email: m.email,
            );
          });
        }
      });
      if (_savedReceiptData.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        try {
          await prefs.remove(_receiptStorageKey);
          if (_receiptImageCache.isNotEmpty) {
            await prefs.setString(
              _receiptCacheKey,
              jsonEncode(_receiptImageCache),
            );
          }
        } catch (_) {
          // Server save already succeeded; image cache is an optional fallback.
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Changes saved successfully')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save changes: $e')));
      }
    } finally {
      if (mounted) setState(() => _savingChanges = false);
    }
  }

  Future<void> _editExpense() async {
    await _loadSavedReceipts();
    if (!mounted) return;
    final titleController = TextEditingController(text: _title);
    final amountController = TextEditingController(text: _amount.toString());
    final payerController = TextEditingController(text: _payer);
    final noteController = TextEditingController(text: _note ?? '');
    String category = _category;
    final categories = <String>[
      'Dining',
      'Groceries',
      'Stay',
      'Travel',
      'Other',
    ];
    bool pickingImages = false;

    // Working copies: nothing is applied until 'Save changes' is tapped.
    final List<String> dialogUrls = List<String>.from(_receiptUrls);
    final List<XFile> dialogFiles = List<XFile>.from(_receipts);
    final List<String> dialogSavedImages = List<String>.from(_savedReceiptData);
    ModalRoute<dynamic>? editDialogRoute;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        editDialogRoute ??= ModalRoute.of(dialogContext);
        return StatefulBuilder(
          builder: (context, setDialogState) => Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620, maxHeight: 820),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Edit Expense',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(dialogContext, false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: titleController,
                            decoration: const InputDecoration(
                              labelText: 'Expense title',
                              prefixIcon: Icon(Icons.receipt_long_outlined),
                              border: OutlineInputBorder(),
                            ),
                            textCapitalization: TextCapitalization.sentences,
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: amountController,
                            decoration: const InputDecoration(
                              labelText: 'Amount (₹)',
                              prefixIcon: Icon(Icons.currency_rupee),
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            value: categories.contains(category)
                                ? category
                                : 'Other',
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              prefixIcon: Icon(Icons.category_outlined),
                              border: OutlineInputBorder(),
                            ),
                            items: categories
                                .map(
                                  (c) => DropdownMenuItem(
                                value: c,
                                child: Text(c),
                              ),
                            )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setDialogState(() => category = value);
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: payerController,
                            readOnly: true,
                            decoration: const InputDecoration(
                              labelText: 'Paid by (not editable here)',
                              prefixIcon: Icon(Icons.person_outline),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: noteController,
                            decoration: const InputDecoration(
                              labelText: 'Note',
                              prefixIcon: Icon(Icons.notes_outlined),
                              border: OutlineInputBorder(),
                              alignLabelWithHint: true,
                            ),
                            minLines: 3,
                            maxLines: 5,
                          ),
                          const SizedBox(height: 22),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3FAF6),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: const Color(0xFFD2EDE1),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'BILL / RECEIPT IMAGES',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF00583A),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${dialogUrls.length + dialogSavedImages.length + dialogFiles.length} image(s) attached',
                                  style: const TextStyle(
                                    color: Color(0xFF64756D),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (dialogUrls.isNotEmpty ||
                                    dialogSavedImages.isNotEmpty ||
                                    dialogFiles.isNotEmpty) ...[
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      for (
                                      int i = 0;
                                      i < dialogUrls.length;
                                      i++
                                      )
                                        _thumbWithClose(
                                          image: _remoteImage(
                                            dialogUrls[i],
                                            width: 88,
                                            height: 88,
                                            fit: BoxFit.cover,
                                          ),
                                          onClose: () => setDialogState(
                                                () => dialogUrls.removeAt(i),
                                          ),
                                        ),
                                      for (
                                      int i = 0;
                                      i < dialogSavedImages.length;
                                      i++
                                      )
                                        _thumbWithClose(
                                          image: Image.memory(
                                            base64Decode(dialogSavedImages[i]),
                                            width: 88,
                                            height: 88,
                                            fit: BoxFit.cover,
                                          ),
                                          onClose: () => setDialogState(
                                                () => dialogSavedImages.removeAt(i),
                                          ),
                                        ),
                                      for (
                                      int i = 0;
                                      i < dialogFiles.length;
                                      i++
                                      )
                                        _thumbWithClose(
                                          image: _localThumb(dialogFiles[i]),
                                          onClose: () => setDialogState(
                                                () => dialogFiles.removeAt(i),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                OutlinedButton.icon(
                                  onPressed: pickingImages
                                      ? null
                                      : () async {
                                    setDialogState(
                                          () => pickingImages = true,
                                    );
                                    try {
                                      final picked = await ImagePicker()
                                          .pickMultiImage(
                                        imageQuality: 85,
                                      );
                                      if (!dialogContext.mounted) return;
                                      if (picked.isNotEmpty) {
                                        dialogFiles.addAll(picked);
                                        setDialogState(() {});
                                      }
                                    } finally {
                                      if (dialogContext.mounted) {
                                        setDialogState(
                                          () => pickingImages = false,
                                        );
                                      }
                                    }
                                  },
                                  icon: pickingImages
                                      ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                      : const Icon(
                                    Icons.add_photo_alternate_outlined,
                                  ),
                                  label: Text(
                                    pickingImages
                                        ? 'Selecting images…'
                                        : 'Add receipt images',
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'New images will be uploaded when you tap Save changes.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64756D),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text('Cancel'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            final parsedAmount = double.tryParse(
                              amountController.text.trim(),
                            );
                            if (titleController.text.trim().isEmpty ||
                                parsedAmount == null ||
                                parsedAmount <= 0 ||
                                payerController.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Please enter a title, amount greater than 0, and payer.',
                                  ),
                                ),
                              );
                              return;
                            }
                            Navigator.pop(dialogContext, true);
                          },
                          icon: const Icon(Icons.save_outlined),
                          label: const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text('Save changes'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          ),
        );
      },
    );

    // showDialog's result can arrive before the closing animation removes
    // the dialog route. Wait before changing the page behind that route.
    await editDialogRoute?.completed;

    final editedTitle = titleController.text.trim();
    final editedAmount =
        double.tryParse(amountController.text.trim()) ?? _amount;
    final editedPayer = payerController.text.trim();
    final editedNote = noteController.text.trim();

    titleController.dispose();
    amountController.dispose();
    payerController.dispose();
    noteController.dispose();

    if (result == true && mounted) {
      setState(() {
        _title = editedTitle;
        _amount = editedAmount;
        _category = category;
        _payer = editedPayer;
        _note = editedNote.isEmpty ? null : editedNote;
        _receiptUrls = List<String>.from(dialogUrls);
        _savedReceiptData = List<String>.from(dialogSavedImages);
        _receipts = List<XFile>.from(dialogFiles);
      });
      await _persistChanges();
    }
  }

  Future<void> _deleteExpense() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete expense?'),
        content: const Text(
          'Are you sure you want to delete this expense?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final id = widget.expense.expenseId.trim();
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Expense ID is missing; this expense cannot be deleted from the server.',
          ),
        ),
      );
      return;
    }

    setState(() => _savingChanges = true);
    try {
      await SplitXRepository.instance.call('expenses.delete', {
        'expenseId': id,
        if (widget.expense.groupId.isNotEmpty)
          'groupId': widget.expense.groupId,
      });
      final prefs = await SharedPreferences.getInstance();
      try {
        await prefs.remove(_receiptStorageKey);
        await prefs.remove(_receiptCacheKey);
      } catch (_) {
        // The expense was deleted on the server; local cache cleanup is best effort.
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Expense deleted successfully')),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not delete expense: $e')));
      }
    } finally {
      if (mounted) setState(() => _savingChanges = false);
    }
  }

  // ============================================================
  // IMAGE HELPERS
  // ============================================================

  Widget _brokenImage({double? width, double? height}) {
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      color: const Color(0xFFF3FAF6),
      child: const Icon(Icons.broken_image_outlined, color: Color(0xFF7A8C83)),
    );
  }

  /// Saved receipt: normal URL or a base64 `data:image/...` string.
  Widget _remoteImage(
      String url, {
        double? width,
        double? height,
        BoxFit fit = BoxFit.contain,
      }) {
    final normalizedUrl = _normalizeReceiptUrl(url);
    final cachedBase64 =
        _receiptImageCache[url] ?? _receiptImageCache[normalizedUrl];
    if (cachedBase64 != null && cachedBase64.isNotEmpty) {
      try {
        return Image.memory(
          base64Decode(cachedBase64),
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) =>
              _brokenImage(width: width, height: height),
        );
      } catch (_) {
        return _brokenImage(width: width, height: height);
      }
    }
    if (normalizedUrl.startsWith('data:image/')) {
      try {
        return Image.memory(
          base64Decode(normalizedUrl.split(',').last),
          width: width,
          height: height,
          fit: fit,
        );
      } catch (_) {
        return _brokenImage(width: width, height: height);
      }
    }
    return Image.network(
      normalizedUrl,
      width: width,
      height: height,
      fit: fit,
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      errorBuilder: (_, __, ___) => _brokenImage(width: width, height: height),
    );
  }

  String _normalizeReceiptUrl(String url) {
    final value = url.trim();
    if (!value.contains('drive.google.com')) return value;
    final fileId =
        RegExp(r'/file/d/([^/]+)').firstMatch(value)?.group(1) ??
            RegExp(r'[?&]id=([^&]+)').firstMatch(value)?.group(1);
    if (fileId == null || fileId.isEmpty) return value;
    return 'https://drive.google.com/thumbnail?id=$fileId&sz=w1600';
  }

  /// Newly picked (not yet uploaded) image thumbnail.
  Widget _localThumb(XFile file) {
    return FutureBuilder<Uint8List>(
      future: file.readAsBytes(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Container(
            width: 88,
            height: 88,
            alignment: Alignment.center,
            color: const Color(0xFFF3FAF6),
            child: snapshot.hasError
                ? const Icon(Icons.broken_image_outlined)
                : const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return Image.memory(
          snapshot.data!,
          width: 88,
          height: 88,
          fit: BoxFit.cover,
        );
      },
    );
  }

  /// Thumbnail with a small close (X) button on its corner.
  Widget _thumbWithClose({
    required Widget image,
    required VoidCallback onClose,
  }) {
    return SizedBox(
      width: 88,
      height: 88,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: image,
            ),
          ),
          Positioned(
            top: -6,
            right: -6,
            child: GestureDetector(
              onTap: onClose,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // COLORS
  // ============================================================

  final Color primaryDark = const Color(0xFF00583A);

  final Color background = const Color(0xFFE8FAF1);

  // ============================================================
  // CATEGORY ICON
  // ============================================================

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Dining':
        return Icons.restaurant;

      case 'Groceries':
        return Icons.shopping_cart_outlined;

      case 'Stay':
        return Icons.hotel_outlined;

      case 'Travel':
        return Icons.local_taxi_outlined;

      case 'Other':
        return Icons.sell_outlined;

      default:
        return Icons.receipt_long_outlined;
    }
  }

  // ============================================================
  // DATE FORMAT
  // ============================================================

  String _formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    int hour = date.hour;

    final String period = hour >= 12 ? 'PM' : 'AM';

    if (hour == 0) {
      hour = 12;
    } else if (hour > 12) {
      hour -= 12;
    }

    final String minute = date.minute.toString().padLeft(2, '0');

    return '${date.day} '
        '${months[date.month - 1]} '
        '${date.year}, '
        '$hour:$minute $period';
  }

  // ============================================================
  // MONEY FORMAT
  // ============================================================

  String _money(double value) {
    return '₹${value.toStringAsFixed(2)}';
  }

  // ============================================================
  // SINGLE RECEIPT IMAGE
  // ============================================================

  Widget _receiptImage(XFile receipt, int index) {
    return FutureBuilder<Uint8List>(
      future: receipt.readAsBytes(),
      builder: (context, snapshot) {
        // ------------------------------------------------------
        // LOADING
        // ------------------------------------------------------

        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            height: 300,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFF3FAF6),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Center(child: CircularProgressIndicator()),
          );
        }

        // ------------------------------------------------------
        // ERROR
        // ------------------------------------------------------

        if (snapshot.hasError || !snapshot.hasData) {
          return Container(
            height: 200,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFFF3FAF6),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFD2EDE1)),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.broken_image_outlined,
                  size: 42,
                  color: Color(0xFF7A8C83),
                ),
                SizedBox(height: 8),
                Text(
                  'Unable to load receipt',
                  style: TextStyle(
                    color: Color(0xFF6F7973),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }

        // ------------------------------------------------------
        // IMAGE
        // ------------------------------------------------------

        return GestureDetector(
          onTap: () {
            _openReceiptFullScreen(snapshot.data!, index);
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.memory(
              snapshot.data!,
              width: double.infinity,
              height: 300,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // FULL SCREEN RECEIPT
  // ============================================================

  void _openReceiptFullScreen(Uint8List bytes, int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) {
          return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              title: Text(
                'Receipt ${index + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            body: Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4,
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // MULTIPLE RECEIPTS
  // ============================================================

  Widget _receiptsWidget() {
    final localReceipts = _receipts;
    final remoteReceipts = _receiptUrls;
    final savedReceipts = _savedReceiptData;
    final totalCount =
        localReceipts.length + remoteReceipts.length + savedReceipts.length;

    if (totalCount == 0) {
      return Container(
        height: 150,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFF3FAF6),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFD2EDE1)),
        ),
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 42,
              color: Color(0xFF7A8C83),
            ),
            SizedBox(height: 8),
            Text(
              'No receipt attached',
              style: TextStyle(
                color: Color(0xFF6F7973),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFFDEF2E7),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$totalCount ${totalCount == 1 ? 'Receipt' : 'Receipts'}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: Color(0xFF00583A),
            ),
          ),
        ),
        const SizedBox(height: 12),
        ...List.generate(remoteReceipts.length, (index) {
          final url = remoteReceipts[index];
          return Container(
            margin: EdgeInsets.only(
              bottom:
              (index == remoteReceipts.length - 1 && localReceipts.isEmpty)
                  ? 0
                  : 14,
            ),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF5FBF8),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD2EDE1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: Color(0xFFDEF2E7),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              color: Color(0xFF00583A),
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Receipt ${index + 1}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF25342D),
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    showDialog<void>(
                      context: context,
                      builder: (context) => Dialog(
                        child: InteractiveViewer(child: _remoteImage(url)),
                      ),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: _remoteImage(
                      url,
                      width: double.infinity,
                      height: 300,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
        ...List.generate(savedReceipts.length, (index) {
          final displayIndex = remoteReceipts.length + index;
          final bytes = base64Decode(savedReceipts[index]);
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF5FBF8),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD2EDE1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                  child: Text(
                    'Receipt ${displayIndex + 1}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                GestureDetector(
                  onTap: () => _openReceiptFullScreen(bytes, displayIndex),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.memory(
                      bytes,
                      width: double.infinity,
                      height: 300,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
        ...List.generate(localReceipts.length, (index) {
          final displayIndex = remoteReceipts.length + index;
          return Container(
            margin: EdgeInsets.only(
              bottom: index == localReceipts.length - 1 ? 0 : 14,
            ),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF5FBF8),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD2EDE1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: Color(0xFFDEF2E7),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${displayIndex + 1}',
                            style: const TextStyle(
                              color: Color(0xFF00583A),
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Receipt ${displayIndex + 1} (pending upload)',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF25342D),
                        ),
                      ),
                    ],
                  ),
                ),
                _receiptImage(localReceipts[index], displayIndex),
              ],
            ),
          );
        }),
      ],
    );
  }

  // ============================================================
  // INFO ROW
  // ============================================================

  Widget _infoRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: Color(0xFFDEF2E7),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFF00583A), size: 21),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF718078),
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF17221D),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MEMBER CARD
  // ============================================================

  Widget _memberCard(ExpenseMember member, int index) {
    final String firstLetter = member.name.isNotEmpty
        ? member.name.substring(0, 1).toUpperCase()
        : '?';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FCFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE0EFE8)),
      ),
      child: Row(
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: const BoxDecoration(
              color: Color(0xFF71F5BC),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                firstLetter,
                style: const TextStyle(
                  color: Color(0xFF00583A),
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF17221D),
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  'Member ${index + 1}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFF718078),
                  ),
                ),
              ],
            ),
          ),

          Text(
            _money(member.amount),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Color(0xFF00583A),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final expense = widget.expense;

    return Scaffold(
      backgroundColor: background,

      // ========================================================
      // APP BAR
      // ========================================================
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        surfaceTintColor: Colors.transparent,

        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
            color: Color(0xFF17221D),
            size: 28,
          ),
          onPressed: () {
            Navigator.pop(context);
          },
        ),

        title: const Text(
          'Expense Details',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: Color(0xFF17221D),
          ),
        ),

        actions: [
          IconButton(
            tooltip: 'Edit expense',
            onPressed: _savingChanges ? null : _editExpense,
            icon: const Icon(Icons.edit_outlined, color: Color(0xFF00583A)),
          ),
          IconButton(
            tooltip: 'Delete expense',
            onPressed: _savingChanges ? null : _deleteExpense,
            icon: const Icon(Icons.delete_outline, color: Colors.red),
          ),
        ],
        centerTitle: true,
      ),

      // ========================================================
      // BODY
      // ========================================================
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
        children: [
          // ======================================================
          // MAIN EXPENSE CARD
          // ======================================================
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFD2EDE1)),
            ),
            child: Column(
              children: [
                Container(
                  width: 62,
                  height: 62,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDEF2E7),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _categoryIcon(_category),
                    size: 30,
                    color: const Color(0xFF00583A),
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF17221D),
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  _money(_amount),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF00583A),
                  ),
                ),

                const SizedBox(height: 6),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDEF2E7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _category,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF00583A),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                Text(
                  _formatDate(expense.dateTime),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF718078),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ======================================================
          // BASIC DETAILS
          // ======================================================
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'EXPENSE INFORMATION',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF718078),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                _infoRow(
                  icon: Icons.group_outlined,
                  title: 'Trip / Split',
                  value: expense.tripName,
                ),

                _infoRow(
                  icon: Icons.person_outline,
                  title: 'Paid by',
                  value: _payer,
                ),

                _infoRow(
                  icon: Icons.category_outlined,
                  title: 'Category',
                  value: _category,
                ),

                _infoRow(
                  icon: Icons.call_split_outlined,
                  title: 'Split type',
                  value: expense.splitMode,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ======================================================
          // SPLIT MEMBERS
          // ======================================================
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'SPLIT BETWEEN',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF718078),
                      ),
                    ),

                    Text(
                      '${_members.length} members',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF00583A),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                if (_members.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'No members found',
                      style: TextStyle(color: Color(0xFF718078)),
                    ),
                  )
                else
                  ...List.generate(_members.length, (index) {
                    return _memberCard(_members[index], index);
                  }),

                const Divider(height: 22),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Expense',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    Text(
                      _money(_amount),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF00583A),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ======================================================
          // NOTE
          // ======================================================
          if (_note != null && _note!.trim().isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          color: Color(0xFFDEF2E7),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.note_alt_outlined,
                          color: Color(0xFF00583A),
                        ),
                      ),

                      const SizedBox(width: 10),

                      const Text(
                        'NOTE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF718078),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5FBF8),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _note!,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: Color(0xFF25342D),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (_note != null && _note!.trim().isNotEmpty)
            const SizedBox(height: 16),

          // ======================================================
          // RECEIPTS
          // ======================================================
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: Color(0xFFDEF2E7),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.receipt_long_outlined,
                        color: Color(0xFF00583A),
                      ),
                    ),

                    const SizedBox(width: 10),

                    const Text(
                      'BILL / RECEIPTS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF718078),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                Row(children: [Expanded(child: _receiptsWidget())]),
                if (_savingChanges) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                ],
              ],
            ),
          ),

          const SizedBox(height: 22),

          // ======================================================
          // TOTAL EXPENSE
          // ======================================================
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: primaryDark,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                const Text(
                  'TOTAL EXPENSE',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  _money(_amount),
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  '${_category} • ${expense.tripName}',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
