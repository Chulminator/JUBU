import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

/// Uploads local gallery files to Firebase Storage and returns download URLs.
class StorageService {
  StorageService._();

  static final StorageService instance = StorageService._();

  final FirebaseStorage _storage = FirebaseStorage.instance;

  bool _isRemote(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  /// Profile / cover / step photo. Skips upload when already a URL.
  Future<String> uploadUserFile({
    required String uid,
    required String localPath,
    required String folder,
  }) async {
    final String trimmed = localPath.trim();
    if (trimmed.isEmpty || _isRemote(trimmed)) {
      return trimmed;
    }
    final File file = File(trimmed);
    if (!file.existsSync()) {
      return trimmed;
    }
    final String name =
        '${DateTime.now().millisecondsSinceEpoch}_${file.uri.pathSegments.last}';
    final Reference ref =
        _storage.ref().child('users').child(uid).child(folder).child(name);
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  Future<String> uploadRecipeFile({
    required String uid,
    required String localPath,
    required String folder,
  }) async {
    final String trimmed = localPath.trim();
    if (trimmed.isEmpty || _isRemote(trimmed)) {
      return trimmed;
    }
    final File file = File(trimmed);
    if (!file.existsSync()) {
      return trimmed;
    }
    final String name =
        '${DateTime.now().millisecondsSinceEpoch}_${file.uri.pathSegments.last}';
    final Reference ref =
        _storage.ref().child('recipes').child(uid).child(folder).child(name);
    await ref.putFile(file);
    return ref.getDownloadURL();
  }
}
