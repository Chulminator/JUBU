import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../services/moderation_service.dart';

/// Bottom sheet: pick a reason and submit a report.
Future<bool> showReportSheet(
  BuildContext context, {
  required Future<void> Function(ReportReason reason, String note) onSubmit,
  String title = 'Report',
}) async {
  ReportReason selected = ReportReason.spam;
  final TextEditingController note = TextEditingController();
  bool busy = false;

  final bool? submitted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (BuildContext sheetContext) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setModal) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(title, style: AppTextStyles.subtitle),
                const SizedBox(height: 8),
                Text(
                  'Reports are reviewed by the JUBU team and cannot be undone '
                  'from the app. False reports may affect your account.',
                  style: AppTextStyles.bodySmall,
                ),
                const SizedBox(height: 12),
                ...ReportReason.values.map(
                  (ReportReason reason) {
                    final bool isSelected = selected == reason;
                    return ListTile(
                      enabled: !busy,
                      leading: Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      title: Text(reason.label, style: AppTextStyles.body),
                      onTap: busy
                          ? null
                          : () => setModal(() => selected = reason),
                    );
                  },
                ),
                TextField(
                  controller: note,
                  enabled: !busy,
                  maxLines: 2,
                  style: AppTextStyles.body,
                  decoration: InputDecoration(
                    hintText: 'Optional details',
                    hintStyle: AppTextStyles.bodySmall,
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          setModal(() => busy = true);
                          try {
                            await onSubmit(selected, note.text);
                            if (sheetContext.mounted) {
                              Navigator.of(sheetContext).pop(true);
                            }
                          } catch (_) {
                            setModal(() => busy = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Could not send report.'),
                                ),
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.onPrimary,
                          ),
                        )
                      : const Text('Submit report'),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => Navigator.of(sheetContext).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          );
        },
      );
    },
  );

  note.dispose();
  return submitted == true;
}
