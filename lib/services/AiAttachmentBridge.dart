import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'AiService.dart';

/// Abstraction for picking images or documents so tests can stub device pickers.
abstract class AiAttachmentPicker {
  Future<AiChatAttachment?> pickImageFromGallery();
  Future<AiChatAttachment?> capturePhoto();
  Future<List<AiChatAttachment>> pickDocuments();
}

/// Device implementation backed by `image_picker` and `file_picker` (v13+).
class DeviceAiAttachmentPicker implements AiAttachmentPicker {
  static const int maxFileBytes = 8 * 1024 * 1024;
  static const List<String> allowedDocExtensions = [
    'pdf',
    'txt',
    'csv',
    'json',
    'md',
    'jpg',
    'jpeg',
    'png',
    'webp',
  ];

  final ImagePicker _imagePicker = ImagePicker();

  @override
  Future<AiChatAttachment?> pickImageFromGallery() async {
    final xfile = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (xfile == null) return null;
    final bytes = await xfile.readAsBytes();
    if (bytes.isEmpty || bytes.length > maxFileBytes) return null;
    final name = xfile.name.isNotEmpty ? xfile.name : 'image.jpg';
    return AiChatAttachment(
      name: name,
      mimeType: _mimeFromName(name, fallback: 'image/jpeg'),
      bytes: bytes,
    );
  }

  @override
  Future<AiChatAttachment?> capturePhoto() async {
    final xfile = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (xfile == null) return null;
    final bytes = await xfile.readAsBytes();
    if (bytes.isEmpty || bytes.length > maxFileBytes) return null;
    final name = xfile.name.isNotEmpty ? xfile.name : 'photo.jpg';
    return AiChatAttachment(
      name: name,
      mimeType: _mimeFromName(name, fallback: 'image/jpeg'),
      bytes: bytes,
    );
  }

  @override
  Future<List<AiChatAttachment>> pickDocuments() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedDocExtensions,
    );
    if (files.isEmpty) return const [];

    final picked = <AiChatAttachment>[];
    for (final file in files.take(4)) {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > maxFileBytes) continue;
      final name = file.name.trim().isNotEmpty ? file.name.trim() : 'document';
      picked.add(
        AiChatAttachment(
          name: name,
          mimeType: _mimeFromName(name, fallback: 'application/pdf'),
          bytes: bytes,
        ),
      );
    }
    return picked;
  }

  static String _mimeFromName(String filename, {required String fallback}) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.csv')) return 'text/csv';
    if (lower.endsWith('.json')) return 'application/json';
    if (lower.endsWith('.md')) return 'text/markdown';
    if (lower.endsWith('.txt') || lower.endsWith('.log')) return 'text/plain';
    return fallback;
  }
}
