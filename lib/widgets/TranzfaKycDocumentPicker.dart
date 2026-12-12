import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/AiAttachmentBridge.dart';
import 'TranzfaUi.dart';

class TranzfaPickedKycDoc {
  final String name;
  final String mimeType;
  final String dataUri;

  const TranzfaPickedKycDoc({
    required this.name,
    required this.mimeType,
    required this.dataUri,
  });
}

class TranzfaKycDocumentPicker {
  static const int maxUploadBytes = 3 * 1024 * 1024;

  @visibleForTesting
  static Future<TranzfaPickedKycDoc?> Function(String label)? testPickOverride;

  static Future<TranzfaPickedKycDoc?> showPickerSheet(
    BuildContext context, {
    required String title,
  }) async {
    if (testPickOverride != null) {
      return testPickOverride!(title);
    }
    final picker = DeviceAiAttachmentPicker();
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        final t = TranzfaTokens.of(modalCtx);
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: t.border)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: t.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: t.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                ListTile(
                  leading: Icon(Icons.photo_camera_outlined, color: t.jade),
                  title: Text('Take photo with camera',
                      style: TextStyle(color: t.textPrimary, fontFamily: 'Inter')),
                  onTap: () => Navigator.pop(modalCtx, 'camera'),
                ),
                ListTile(
                  leading: Icon(Icons.photo_library_outlined, color: t.jade),
                  title: Text('Choose photo from gallery',
                      style: TextStyle(color: t.textPrimary, fontFamily: 'Inter')),
                  onTap: () => Navigator.pop(modalCtx, 'gallery'),
                ),
                ListTile(
                  leading: Icon(Icons.upload_file_outlined, color: t.jade),
                  title: Text('Upload image or PDF document',
                      style: TextStyle(color: t.textPrimary, fontFamily: 'Inter')),
                  onTap: () => Navigator.pop(modalCtx, 'file'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source == null || !context.mounted) return null;

    final picked = switch (source) {
      'camera' => await picker.capturePhoto(),
      'gallery' => await picker.pickImageFromGallery(),
      'file' => (await picker.pickDocuments()).firstOrNull,
      _ => null,
    };
    if (picked == null) return null;

    if (picked.bytes.length > maxUploadBytes) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Document exceeds 3 MB limit. Choose a clearer compressed image or PDF.'),
          ),
        );
      }
      return null;
    }

    final encoded = base64Encode(picked.bytes);
    return TranzfaPickedKycDoc(
      name: picked.name,
      mimeType: picked.mimeType,
      dataUri: 'data:${picked.mimeType};base64,$encoded',
    );
  }
}
