import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  String _sanitize(String s) =>
      s.replaceAll(RegExp(r'[^\w\d\-.]'), '_');

  /// Uploads a file and reports progress via [onProgress] (0.0 – 1.0).
  /// Returns the public download URL.
  Future<({String downloadURL, String storagePath})> uploadSurveyFile({
    required String projectId,
    required String category,
    required String subcategory,
    required String progressive,
    required File file,
    void Function(double)? onProgress,
  }) async {
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_${file.path.split('/').last}';
    final storagePath = [
      'surveys',
      _sanitize(projectId),
      _sanitize(category),
      _sanitize(subcategory),
      _sanitize(progressive),
      _sanitize(fileName),
    ].join('/');

    final ref = _storage.ref(storagePath);
    final task = ref.putFile(file);

    task.snapshotEvents.listen((snapshot) {
      final progress = snapshot.bytesTransferred / snapshot.totalBytes;
      onProgress?.call(progress);
    });

    await task;
    final downloadURL = await ref.getDownloadURL();
    return (downloadURL: downloadURL, storagePath: storagePath);
  }

  Future<void> deleteFile(String storagePath) async {
    await _storage.ref(storagePath).delete();
  }
}
