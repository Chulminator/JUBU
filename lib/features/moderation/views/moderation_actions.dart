import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../auth/providers/user_provider.dart';
import '../services/moderation_service.dart';
import 'report_sheet.dart';

/// Shared Block / Report actions for profile & recipe screens.
Future<void> showModerationMenu(
  BuildContext context, {
  required String targetUid,
  String? recipeId,
  String? handle,
  VoidCallback? onBlocked,
}) async {
  final UserProvider users = context.read<UserProvider>();
  if (targetUid.isEmpty || targetUid == users.currentUser.uid) {
    return;
  }
  final bool alreadyBlocked = users.isBlocked(targetUid);
  final String label = (handle != null && handle.trim().isNotEmpty)
      ? '@${handle.trim()}'
      : 'this cook';

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.cardBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (BuildContext sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(recipeId == null ? 'Report $label' : 'Report recipe'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final bool sent = await showReportSheet(
                  context,
                  title: recipeId == null ? 'Report cook' : 'Report recipe',
                  onSubmit: (ReportReason reason, String note) {
                    return ModerationService.instance.submitReport(
                      reporterId: users.currentUser.uid,
                      reason: reason,
                      targetUid: targetUid,
                      recipeId: recipeId,
                      note: note,
                    );
                  },
                );
                if (sent && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Report submitted. Thank you.')),
                  );
                }
              },
            ),
            ListTile(
              leading: Icon(
                alreadyBlocked ? Icons.lock_open_outlined : Icons.block,
                color: alreadyBlocked ? null : AppColors.error,
              ),
              title: Text(
                alreadyBlocked ? 'Unblock $label' : 'Block $label',
                style: TextStyle(
                  color: alreadyBlocked ? null : AppColors.error,
                ),
              ),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                if (alreadyBlocked) {
                  final bool ok = await users.unblockUser(targetUid);
                  if (!context.mounted) {
                    return;
                  }
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok ? 'Unblocked $label' : 'Could not unblock.',
                      ),
                    ),
                  );
                  return;
                }
                final bool? confirmed = await showDialog<bool>(
                  context: context,
                  builder: (BuildContext dialogContext) {
                    return AlertDialog(
                      title: Text('Block $label?'),
                      content: const Text(
                        'Their recipes leave your feeds, and neither of you '
                        'can message the other. Any follow between you is '
                        'removed. Unblock does not follow them again.',
                      ),
                      actions: <Widget>[
                        TextButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(true),
                          child: Text(
                            'Block',
                            style: TextStyle(color: AppColors.error),
                          ),
                        ),
                      ],
                    );
                  },
                );
                if (confirmed != true || !context.mounted) {
                  return;
                }
                final bool ok = await users.blockUser(targetUid);
                if (!context.mounted) {
                  return;
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok ? 'Blocked $label' : 'Could not block.'),
                  ),
                );
                if (ok) {
                  onBlocked?.call();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Cancel'),
              onTap: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      );
    },
  );
}
