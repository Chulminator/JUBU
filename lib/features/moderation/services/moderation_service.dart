import 'package:cloud_firestore/cloud_firestore.dart';

/// Report reasons shown in the report sheet.
enum ReportReason {
  spam,
  harassment,
  inappropriate,
  misleadingDietary,
  other,
}

extension ReportReasonX on ReportReason {
  String get label {
    switch (this) {
      case ReportReason.spam:
        return 'Spam or scam';
      case ReportReason.harassment:
        return 'Harassment or hate';
      case ReportReason.inappropriate:
        return 'Inappropriate content';
      case ReportReason.misleadingDietary:
        return 'Misleading dietary / safety claims';
      case ReportReason.other:
        return 'Other';
    }
  }

  String get firestoreValue => name;
}

/// Blocks live on the user profile; reports go to a moderation inbox collection.
class ModerationService {
  ModerationService._();

  static final ModerationService instance = ModerationService._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> submitReport({
    required String reporterId,
    required ReportReason reason,
    String? targetUid,
    String? recipeId,
    String? note,
  }) async {
    if (reporterId.isEmpty) {
      throw StateError('Not signed in');
    }
    final String? target = targetUid?.trim();
    final String? recipe = recipeId?.trim();
    if ((target == null || target.isEmpty) &&
        (recipe == null || recipe.isEmpty)) {
      throw StateError('Nothing to report');
    }
    await _db.collection('reports').add(<String, dynamic>{
      'reporterId': reporterId,
      'targetUid': target ?? '',
      'recipeId': recipe ?? '',
      'reason': reason.firestoreValue,
      'note': (note ?? '').trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
