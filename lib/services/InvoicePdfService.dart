import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../models/BankingModels.dart';

class _DecodedLogoImage {
  final int width;
  final int height;
  final Uint8List flateRgbBytes;

  const _DecodedLogoImage({
    required this.width,
    required this.height,
    required this.flateRgbBytes,
  });
}

/// Pure-Dart PDF 1.4 generator and native share/open bridge for Tranzfa invoices.
class InvoicePdfService {
  static const MethodChannel _channel = MethodChannel('com.tranzfa.app/pdf');

  static bool get _skipNativeChannel =>
      !kIsWeb && Platform.environment['FLUTTER_TEST'] == 'true';

  /// Optional test overrides for platform share/open/save operations.
  static Future<bool> Function(Uint8List bytes, String fileName, String title)?
      debugShareOverride;
  static Future<bool> Function(Uint8List bytes, String fileName, String title)?
      debugOpenOverride;
  static Future<String?> Function(Uint8List bytes, String fileName)?
      debugSaveOverride;

  /// Build a formatted A4 `%PDF-1.4` invoice document with optional embedded logo image.
  static Future<Uint8List> buildInvoicePdfBytes({
    required TranzfaInvoice invoice,
    required String issuerName,
    required String accountNumber,
    String bankName = 'Tranzfa Bank',
    Uint8List? logoBytes,
  }) async {
    final effectiveIssuer = issuerName.trim().isNotEmpty
        ? issuerName.trim()
        : (invoice.businessName.trim().isNotEmpty
            ? invoice.businessName.trim()
            : 'Tranzfa Merchant');
    final effectiveLogo = logoBytes ?? invoice.businessLogoBytes;
    final decodedLogo = effectiveLogo != null && effectiveLogo.isNotEmpty
        ? await _decodeLogoToFlateRgb(effectiveLogo)
        : null;

    final content = _buildPageContentStream(
      invoice: invoice,
      issuerName: effectiveIssuer,
      accountNumber: accountNumber,
      bankName: bankName,
      logo: decodedLogo,
    );
    final contentBytes = latin1.encode(content);

    final builder = BytesBuilder(copy: false);
    final offsets = <int>[];

    void addAscii(String text) => builder.add(latin1.encode(text));

    // Binary PDF comment header
    builder.add(const [0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34, 0x0A]);
    builder.add(const [0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

    // 1: Catalog
    offsets.add(builder.length);
    addAscii('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    // 2: Pages
    offsets.add(builder.length);
    addAscii('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');

    // 3: Page (A4 595.28 x 841.89 pt)
    offsets.add(builder.length);
    final xObjPart = decodedLogo != null ? ' /XObject << /Im1 7 0 R >>' : '';
    addAscii(
      '3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595.28 841.89] '
      '/Resources << /Font << /F1 4 0 R /F2 5 0 R >>$xObjPart >> '
      '/Contents 6 0 R >>\nendobj\n',
    );

    // 4: Regular Font
    offsets.add(builder.length);
    addAscii(
      '4 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>\nendobj\n',
    );

    // 5: Bold Font
    offsets.add(builder.length);
    addAscii(
      '5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>\nendobj\n',
    );

    // 6: Content Stream
    offsets.add(builder.length);
    addAscii('6 0 obj\n<< /Length ${contentBytes.length} >>\nstream\n');
    builder.add(contentBytes);
    addAscii('\nendstream\nendobj\n');

    // 7: Optional Logo Image XObject
    if (decodedLogo != null) {
      offsets.add(builder.length);
      addAscii(
        '7 0 obj\n<< /Type /XObject /Subtype /Image '
        '/Width ${decodedLogo.width} /Height ${decodedLogo.height} '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 '
        '/Filter /FlateDecode /Length ${decodedLogo.flateRgbBytes.length} >>\nstream\n',
      );
      builder.add(decodedLogo.flateRgbBytes);
      addAscii('\nendstream\nendobj\n');
    }

    final xrefStart = builder.length;
    final objectCount = offsets.length + 1;
    addAscii('xref\n0 $objectCount\n');
    addAscii('0000000000 65535 f \n');
    for (final offset in offsets) {
      addAscii('${offset.toString().padLeft(10, '0')} 00000 n \n');
    }
    addAscii(
      'trailer\n<< /Size $objectCount /Root 1 0 R >>\n'
      'startxref\n$xrefStart\n%%EOF\n',
    );

    return builder.toBytes();
  }

  /// Open Android system share sheet or fallback to app document storage.
  static Future<bool> shareInvoicePdf({
    required Uint8List pdfBytes,
    required String invoiceNumber,
  }) async {
    final fileName = '${_safeFileStem(invoiceNumber)}.pdf';
    final title = 'Invoice $invoiceNumber';
    final override = debugShareOverride;
    if (override != null) {
      return override(pdfBytes, fileName, title);
    }
    if (!_skipNativeChannel) {
      try {
        final ok = await _channel.invokeMethod<bool>('sharePdf', {
          'bytes': pdfBytes,
          'fileName': fileName,
          'title': title,
        });
        if (ok == true) return true;
      } catch (_) {
        // Fall through cleanly on non-Android targets.
      }
    }
    final saved = await saveInvoicePdf(
      pdfBytes: pdfBytes,
      invoiceNumber: invoiceNumber,
    );
    return saved != null;
  }

  /// Open the PDF directly in a viewer app when supported on device.
  static Future<bool> openInvoicePdf({
    required Uint8List pdfBytes,
    required String invoiceNumber,
  }) async {
    final fileName = '${_safeFileStem(invoiceNumber)}.pdf';
    final title = 'Invoice $invoiceNumber';
    final override = debugOpenOverride;
    if (override != null) {
      return override(pdfBytes, fileName, title);
    }
    if (_skipNativeChannel) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openPdf', {
        'bytes': pdfBytes,
        'fileName': fileName,
        'title': title,
      });
      if (ok == true) return true;
    } catch (_) {
      // Ignore missing platform channel outside Android runtime.
    }
    return false;
  }

  /// Save the generated PDF into device Downloads or application documents folder.
  static Future<String?> saveInvoicePdf({
    required Uint8List pdfBytes,
    required String invoiceNumber,
  }) async {
    final fileName = '${_safeFileStem(invoiceNumber)}.pdf';
    final override = debugSaveOverride;
    if (override != null) {
      return override(pdfBytes, fileName);
    }
    if (_skipNativeChannel) {
      return 'invoices/$fileName';
    }
    try {
      final androidSaved = await _channel.invokeMethod<String?>('savePdf', {
        'bytes': pdfBytes,
        'fileName': fileName,
      });
      if (androidSaved != null && androidSaved.isNotEmpty) {
        return androidSaved;
      }
    } catch (_) {
      // Fallback cleanly to path_provider / temp directory.
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final outDir = Directory('${dir.path}${Platform.pathSeparator}invoices');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }
      final file = File('${outDir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(pdfBytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Future<_DecodedLogoImage?> _decodeLogoToFlateRgb(
    Uint8List rawBytes,
  ) async {
    final purePng = _tryDecodeSmallPngToFlateRgb(rawBytes);
    if (purePng != null) return purePng;

    try {
      final codec = await ui
          .instantiateImageCodec(rawBytes, targetWidth: 240)
          .timeout(const Duration(seconds: 3));
      final frame =
          await codec.getNextFrame().timeout(const Duration(seconds: 3));
      final image = frame.image;
      final w = image.width;
      final h = image.height;
      final byteData = await image
          .toByteData(format: ui.ImageByteFormat.rawRgba)
          .timeout(const Duration(seconds: 3));
      image.dispose();
      codec.dispose();
      if (byteData == null || w <= 0 || h <= 0) return null;

      final rgb = _rgbaToOpaqueRgb(byteData.buffer.asUint8List(), w, h);
      final compressed = Uint8List.fromList(zlib.encode(rgb));
      return _DecodedLogoImage(
        width: w,
        height: h,
        flateRgbBytes: compressed,
      );
    } catch (_) {
      return null;
    }
  }

  static Uint8List _rgbaToOpaqueRgb(Uint8List rgba, int width, int height) {
    final rgb = Uint8List(width * height * 3);
    var outIdx = 0;
    for (var i = 0; i + 3 < rgba.length && outIdx + 2 < rgb.length; i += 4) {
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];
      final a = rgba[i + 3];
      if (a == 255) {
        rgb[outIdx++] = r;
        rgb[outIdx++] = g;
        rgb[outIdx++] = b;
      } else if (a == 0) {
        rgb[outIdx++] = 255;
        rgb[outIdx++] = 255;
        rgb[outIdx++] = 255;
      } else {
        final inv = 255 - a;
        rgb[outIdx++] = ((r * a + 255 * inv) ~/ 255).clamp(0, 255);
        rgb[outIdx++] = ((g * a + 255 * inv) ~/ 255).clamp(0, 255);
        rgb[outIdx++] = ((b * a + 255 * inv) ~/ 255).clamp(0, 255);
      }
    }
    return rgb;
  }

  /// Fast pure-Dart PNG decoder for un-interlaced 8-bit RGB/RGBA PNGs up to 512px,
  /// ensuring deterministic execution across Flutter runtime and FakeAsync test zones.
  static _DecodedLogoImage? _tryDecodeSmallPngToFlateRgb(Uint8List bytes) {
    const sig = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < 33) return null;
    for (var i = 0; i < sig.length; i++) {
      if (bytes[i] != sig[i]) return null;
    }
    try {
      var pos = 8;
      int? width;
      int? height;
      int? bitDepth;
      int? colorType;
      int? interlace;
      final idatBuilder = BytesBuilder(copy: false);

      while (pos + 12 <= bytes.length) {
        final chunkLen = ByteData.sublistView(bytes, pos, pos + 4).getUint32(0);
        final chunkType = ascii.decode(bytes.sublist(pos + 4, pos + 8));
        final dataStart = pos + 8;
        final dataEnd = dataStart + chunkLen;
        if (dataEnd + 4 > bytes.length) break;

        if (chunkType == 'IHDR' && chunkLen >= 13) {
          final ihdr = ByteData.sublistView(bytes, dataStart, dataEnd);
          width = ihdr.getUint32(0);
          height = ihdr.getUint32(4);
          bitDepth = bytes[dataStart + 8];
          colorType = bytes[dataStart + 9];
          interlace = bytes[dataStart + 12];
        } else if (chunkType == 'IDAT') {
          idatBuilder.add(bytes.sublist(dataStart, dataEnd));
        } else if (chunkType == 'IEND') {
          break;
        }
        pos = dataEnd + 4;
      }

      if (width == null ||
          height == null ||
          width <= 0 ||
          height <= 0 ||
          width > 512 ||
          height > 512 ||
          bitDepth != 8 ||
          (colorType != 2 && colorType != 6) ||
          interlace != 0) {
        return null;
      }

      final bpp = colorType == 6 ? 4 : 3;
      final stride = width * bpp;
      final raw = Uint8List.fromList(zlib.decode(idatBuilder.toBytes()));
      if (raw.length < height * (stride + 1)) return null;

      final reconstructed = Uint8List(height * stride);
      for (var row = 0; row < height; row++) {
        final filter = raw[row * (stride + 1)];
        final srcOff = row * (stride + 1) + 1;
        final dstOff = row * stride;
        for (var col = 0; col < stride; col++) {
          final x = raw[srcOff + col];
          final a = col >= bpp ? reconstructed[dstOff + col - bpp] : 0;
          final b = row > 0 ? reconstructed[(row - 1) * stride + col] : 0;
          final c = (row > 0 && col >= bpp)
              ? reconstructed[(row - 1) * stride + col - bpp]
              : 0;
          final int val;
          switch (filter) {
            case 0:
              val = x;
              break;
            case 1:
              val = (x + a) & 0xFF;
              break;
            case 2:
              val = (x + b) & 0xFF;
              break;
            case 3:
              val = (x + ((a + b) >> 1)) & 0xFF;
              break;
            case 4:
              val = (x + _paethPredictor(a, b, c)) & 0xFF;
              break;
            default:
              return null;
          }
          reconstructed[dstOff + col] = val;
        }
      }

      final rgb = bpp == 4
          ? _rgbaToOpaqueRgb(reconstructed, width, height)
          : reconstructed;
      return _DecodedLogoImage(
        width: width,
        height: height,
        flateRgbBytes: Uint8List.fromList(zlib.encode(rgb)),
      );
    } catch (_) {
      return null;
    }
  }

  static int _paethPredictor(int a, int b, int c) {
    final p = a + b - c;
    final pa = (p - a).abs();
    final pb = (p - b).abs();
    final pc = (p - c).abs();
    if (pa <= pb && pa <= pc) return a;
    if (pb <= pc) return b;
    return c;
  }

  static String _buildPageContentStream({
    required TranzfaInvoice invoice,
    required String issuerName,
    required String accountNumber,
    required String bankName,
    _DecodedLogoImage? logo,
  }) {
    final s = StringBuffer();

    void setFill(double r, double g, double b) =>
        s.writeln('${r.toStringAsFixed(3)} ${g.toStringAsFixed(3)} ${b.toStringAsFixed(3)} rg');

    void setStroke(double r, double g, double b) =>
        s.writeln('${r.toStringAsFixed(3)} ${g.toStringAsFixed(3)} ${b.toStringAsFixed(3)} RG');

    void fillRect(double x, double y, double w, double h) =>
        s.writeln('${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re f');

    void strokeRect(double x, double y, double w, double h) =>
        s.writeln('${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} ${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re S');

    void drawLine(double x1, double y1, double x2, double y2, {double width = 0.75}) {
      s.writeln('${width.toStringAsFixed(2)} w');
      s.writeln('${x1.toStringAsFixed(2)} ${y1.toStringAsFixed(2)} m ${x2.toStringAsFixed(2)} ${y2.toStringAsFixed(2)} l S');
    }

    void drawText(
      String text,
      double x,
      double y, {
      bool bold = false,
      double size = 10,
      List<double> color = const [0.031, 0.102, 0.220],
    }) {
      setFill(color[0], color[1], color[2]);
      s.writeln('BT');
      s.writeln('/${bold ? 'F2' : 'F1'} ${size.toStringAsFixed(1)} Tf');
      s.writeln('${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} Td');
      s.writeln('(${_escapePdfString(text)}) Tj');
      s.writeln('ET');
    }

    void drawRightText(
      String text,
      double rightX,
      double y, {
      bool bold = false,
      double size = 10,
      List<double> color = const [0.031, 0.102, 0.220],
    }) {
      final estWidth = _estimateTextWidth(text, size, bold: bold);
      drawText(
        text,
        math.max(40, rightX - estWidth),
        y,
        bold: bold,
        size: size,
        color: color,
      );
    }

    const pageW = 595.28;
    const margin = 42.0;
    const contentW = pageW - (margin * 2);

    // 1. Crisp white canvas + deep sapphire header band
    setFill(1, 1, 1);
    fillRect(0, 0, pageW, 841.89);

    // Header band (y: 726 .. 842)
    setFill(0.008, 0.043, 0.125); // #020B20 Tranzfa Navy
    fillRect(0, 728, pageW, 114);
    setFill(0.039, 0.275, 0.549); // #0A468C Royal Sapphire accent strip
    fillRect(0, 723, pageW, 5);

    var headerTextX = margin;
    if (logo != null) {
      // Bounded white badge container for user's uploaded logo
      const badgeSize = 54.0;
      const badgeX = margin;
      const badgeY = 755.0;
      setFill(1, 1, 1);
      fillRect(badgeX, badgeY, badgeSize, badgeSize);

      final scale = math.min(
        (badgeSize - 6) / logo.width,
        (badgeSize - 6) / logo.height,
      );
      final drawW = logo.width * scale;
      final drawH = logo.height * scale;
      final drawX = badgeX + (badgeSize - drawW) / 2;
      final drawY = badgeY + (badgeSize - drawH) / 2;
      s.writeln('q');
      s.writeln(
        '${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} '
        '${drawX.toStringAsFixed(2)} ${drawY.toStringAsFixed(2)} cm',
      );
      s.writeln('/Im1 Do');
      s.writeln('Q');
      headerTextX = margin + badgeSize + 14;
    }

    drawText(
      _clip(issuerName, 32),
      headerTextX,
      792,
      bold: true,
      size: 17,
      color: const [1, 1, 1],
    );
    drawText(
      'Business Invoice | $bankName',
      headerTextX,
      773,
      bold: false,
      size: 10,
      color: const [0.76, 0.85, 0.96],
    );

    // Right side INVOICE title & number
    drawRightText(
      'INVOICE',
      pageW - margin,
      792,
      bold: true,
      size: 20,
      color: const [1, 1, 1],
    );
    drawRightText(
      invoice.invoiceNumber,
      pageW - margin,
      774,
      bold: true,
      size: 10.5,
      color: const [0.65, 0.84, 1.0],
    );
    final isPaid = invoice.status == 'PAID';
    drawRightText(
      isPaid ? 'STATUS: PAID' : 'STATUS: AWAITING PAYMENT',
      pageW - margin,
      756,
      bold: true,
      size: 9.5,
      color: isPaid ? const [0.55, 0.95, 0.72] : const [0.95, 0.96, 1.0],
    );

    // 2. Parties & Invoice Metadata Block
    var y = 696.0;
    setFill(0.957, 0.965, 0.980); // #F4F6FA
    fillRect(margin, 616, contentW, 88);
    setStroke(0.847, 0.886, 0.941); // #D8E2F0
    s.writeln('0.8 w');
    strokeRect(margin, 616, contentW, 88);

    // Left Column: Issued From
    drawText('ISSUED FROM', margin + 14, y - 8, bold: true, size: 8.5, color: const [0.318, 0.388, 0.490]);
    drawText(_clip(issuerName, 36), margin + 14, y - 24, bold: true, size: 11);
    drawText('Account (NUBAN): $accountNumber', margin + 14, y - 40, size: 9.5, color: const [0.22, 0.29, 0.40]);
    drawText('Bank: $bankName Nigeria', margin + 14, y - 54, size: 9.5, color: const [0.22, 0.29, 0.40]);

    // Right Column: Bill To
    const rightColX = margin + 275.0;
    final dateStr =
        '${invoice.createdAt.year}-${invoice.createdAt.month.toString().padLeft(2, '0')}-${invoice.createdAt.day.toString().padLeft(2, '0')}';
    drawText('BILL TO', rightColX, y - 8, bold: true, size: 8.5, color: const [0.318, 0.388, 0.490]);
    drawText(_clip(invoice.customerName, 34), rightColX, y - 24, bold: true, size: 11);
    final contactLine = invoice.customerContact.trim().isNotEmpty
        ? _clip(invoice.customerContact.trim(), 38)
        : 'Direct Naira Settlement';
    drawText(contactLine, rightColX, y - 40, size: 9.5, color: const [0.22, 0.29, 0.40]);
    drawText(
      'Issued: $dateStr  |  ${invoice.dueDateText}',
      rightColX,
      y - 54,
      size: 9.5,
      color: const [0.039, 0.275, 0.549],
      bold: true,
    );

    // 3. Itemized Line Items Table
    y = 588.0;
    setFill(0.918, 0.941, 0.973); // #EAF0F8
    fillRect(margin, y - 6, contentW, 24);
    drawText('DESCRIPTION', margin + 10, y + 2, bold: true, size: 9);
    drawRightText('QTY', margin + 320, y + 2, bold: true, size: 9);
    drawRightText('UNIT PRICE', margin + 412, y + 2, bold: true, size: 9);
    drawRightText('AMOUNT', margin + contentW - 10, y + 2, bold: true, size: 9);

    y -= 24;
    final maxItemsToRender = math.min(invoice.items.length, 16);
    for (var i = 0; i < maxItemsToRender; i++) {
      final item = invoice.items[i];
      final descLines = _wrapText(item.description, 44);
      final rowHeight = math.max(24.0, descLines.length * 13.0 + 10.0);

      if (i.isOdd) {
        setFill(0.985, 0.990, 0.998);
        fillRect(margin, y - rowHeight + 16, contentW, rowHeight);
      }

      for (var l = 0; l < descLines.length; l++) {
        drawText(
          descLines[l],
          margin + 10,
          y - (l * 13.0),
          bold: l == 0,
          size: 9.5,
        );
      }
      drawRightText('${item.quantity}', margin + 320, y, size: 9.5);
      drawRightText(_formatNgn(item.unitPrice), margin + 412, y, size: 9.5);
      drawRightText(
        _formatNgn(item.total),
        margin + contentW - 10,
        y,
        bold: true,
        size: 9.5,
      );

      final bottomY = y - rowHeight + 16;
      setStroke(0.847, 0.886, 0.941);
      drawLine(margin, bottomY, margin + contentW, bottomY, width: 0.5);
      y = bottomY - 14;
      if (y < 235) break;
    }

    // 4. Totals Box (right-aligned)
    final totalsTopY = math.max(y - 6, 195.0);
    const boxW = 225.0;
    const boxX = margin + contentW - boxW;
    setFill(0.957, 0.965, 0.980);
    fillRect(boxX, totalsTopY - 78, boxW, 82);
    setStroke(0.847, 0.886, 0.941);
    strokeRect(boxX, totalsTopY - 78, boxW, 82);

    drawText('Subtotal', boxX + 12, totalsTopY - 14, size: 9.5, color: const [0.318, 0.388, 0.490]);
    drawRightText(_formatNgn(invoice.totalAmount), boxX + boxW - 12, totalsTopY - 14, bold: true, size: 9.5);

    drawText('Transfer Processing Fee', boxX + 12, totalsTopY - 32, size: 9.5, color: const [0.318, 0.388, 0.490]);
    drawRightText('NGN 0.00', boxX + boxW - 12, totalsTopY - 32, bold: true, size: 9.5);

    setFill(0.039, 0.275, 0.549); // #0A468C total bar
    fillRect(boxX, totalsTopY - 78, boxW, 30);
    drawText('TOTAL DUE', boxX + 12, totalsTopY - 67, bold: true, size: 10.5, color: const [1, 1, 1]);
    drawRightText(
      _formatNgn(invoice.totalAmount),
      boxX + boxW - 12,
      totalsTopY - 67,
      bold: true,
      size: 11.5,
      color: const [1, 1, 1],
    );

    // 5. Optional Customer Notes (left of totals box)
    if (invoice.notes.trim().isNotEmpty) {
      drawText('NOTES & TERMS', margin, totalsTopY - 14, bold: true, size: 8.5, color: const [0.318, 0.388, 0.490]);
      final noteLines = _wrapText(invoice.notes.trim(), 42);
      for (var i = 0; i < math.min(noteLines.length, 4); i++) {
        drawText(noteLines[i], margin, totalsTopY - 30 - (i * 12.5), size: 9, color: const [0.22, 0.29, 0.40]);
      }
    }

    // 6. Payment Instructions & Instant Pay Footer
    setFill(0.957, 0.965, 0.980);
    fillRect(margin, 56, contentW, 74);
    setStroke(0.039, 0.275, 0.549);
    s.writeln('1.0 w');
    strokeRect(margin, 56, contentW, 74);

    drawText(
      'HOW TO PAY THIS INVOICE INSTANTLY',
      margin + 14,
      112,
      bold: true,
      size: 9,
      color: const [0.039, 0.275, 0.549],
    );
    drawText(
      'Bank Transfer: $accountNumber ($bankName)  |  Account Name: ${_clip(issuerName, 30)}',
      margin + 14,
      94,
      bold: true,
      size: 9.5,
    );
    drawText(
      'Instant Pay Link: ${_clip(invoice.paymentLink, 64)}',
      margin + 14,
      76,
      size: 9,
      color: const [0.22, 0.29, 0.40],
    );

    drawText(
      'Generated with Tranzfa AI Invoice & PDF Service | Free Business Tool',
      margin,
      30,
      size: 8.5,
      color: const [0.45, 0.52, 0.62],
    );

    return s.toString();
  }

  static String _formatNgn(double amount) {
    final parts = amount.toStringAsFixed(2).split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return 'NGN $intPart.${parts[1]}';
  }

  static double _estimateTextWidth(String text, double fontSize, {bool bold = false}) {
    final factor = bold ? 0.555 : 0.52;
    return text.length * fontSize * factor;
  }

  static String _safeFileStem(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return cleaned.isEmpty ? 'Tranzfa_Invoice' : cleaned;
  }

  static String _clip(String text, int maxChars) {
    final sanitized = _sanitizeAscii(text);
    if (sanitized.length <= maxChars) return sanitized;
    return '${sanitized.substring(0, maxChars - 3)}...';
  }

  static List<String> _wrapText(String text, int maxCharsPerLine) {
    final sanitized = _sanitizeAscii(text);
    if (sanitized.isEmpty) return ['Item'];
    final words = sanitized.split(RegExp(r'\s+'));
    final lines = <String>[];
    var current = '';
    for (final w in words) {
      if (current.isEmpty) {
        current = w;
      } else if (current.length + 1 + w.length <= maxCharsPerLine) {
        current = '$current $w';
      } else {
        lines.add(current);
        current = w;
      }
    }
    if (current.isNotEmpty) lines.add(current);
    return lines;
  }

  static String _sanitizeAscii(String raw) {
    return raw
        .replaceAll('₦', 'NGN ')
        .replaceAll('•', '|')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _escapePdfString(String raw) {
    return _sanitizeAscii(raw)
        .replaceAll('\\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');
  }
}
