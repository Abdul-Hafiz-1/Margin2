import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';

class AttachmentService {
  static const _uuid = Uuid();

  Future<List<Attachment>> pickAttachments({
    required String journalEntryId,
  }) async {
    final files = await FilePicker.pickFiles(
      type: FileType.any,
    );

    if (files.isEmpty) {
      return [];
    }

    final attachments = <Attachment>[];
    for (final file in files) {
      final path = file.path;
      if (path == null || path.isEmpty) continue;
      int sizeBytes = 0;
      if (!kIsWeb) {
        try {
          sizeBytes = File(path).lengthSync();
        } catch (_) {}
      }
      attachments.add(
        Attachment(
          id: 'att_${_uuid.v4()}',
          journalEntryId: journalEntryId,
          fileName: file.name,
          localPath: path,
          mimeType: _inferMimeType(file.name),
          sizeBytes: sizeBytes,
          uploadStatus: AttachmentUploadStatus.pending,
          createdAt: DateTime.now(),
        ),
      );
    }
    return attachments;
  }

  static String _inferMimeType(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'webp':
        return 'image/webp';
      case 'pdf':
        return 'application/pdf';
      case 'm4a':
        return 'audio/mp4';
      case 'mp3':
        return 'audio/mpeg';
      case 'wav':
        return 'audio/wav';
      case 'txt':
        return 'text/plain';
      case 'md':
        return 'text/markdown';
      default:
        return 'application/octet-stream';
    }
  }
}
