import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

const _pdfDownloadChannel = MethodChannel('splitx/pdf_download');

Future<bool> savePdf(Uint8List bytes, String filename) async {
  if (Platform.isAndroid) {
    try {
      final savedPath = await _pdfDownloadChannel
          .invokeMethod<String>('savePdf', {
            'bytes': bytes,
            'filename': filename,
          })
          .timeout(const Duration(seconds: 30));
      if (savedPath == null || savedPath.isEmpty) {
        throw PlatformException(
          code: 'PDF_SAVE_FAILED',
          message: 'The PDF was not saved to Downloads.',
        );
      }
      return true;
    } on PlatformException {
      await Printing.sharePdf(bytes: bytes, filename: filename);
      return false;
    } on MissingPluginException {
      await Printing.sharePdf(bytes: bytes, filename: filename);
      return false;
    } on TimeoutException {
      await Printing.sharePdf(bytes: bytes, filename: filename);
      return false;
    }
  }

  await Printing.sharePdf(bytes: bytes, filename: filename);
  return false;
}
