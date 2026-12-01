import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/user_provider.dart';
import '../../auth/services/user_service.dart';

/// Manage cooks you have blocked.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  bool _loading = true;
  Map<String, UserModel> _profiles = <String, UserModel>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final List<String> ids =
        context.read<UserProvider>().currentUser.blockedUids;
    final Map<String, UserModel> map = <String, UserModel>{};
    for (final String uid in ids) {
      try {
        final UserModel? user = await UserService.instance.fetch(uid);
        if (user != null) {
          map[uid] = user;
        }
      } catch (_) {}
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _profiles = map;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<String> ids =
        context.watch<UserProvider>().currentUser.blockedUids;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: const Text('Blocked cooks'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : ids.isEmpty
              ? Center(
                  child: Text(
                    'You have not blocked anyone.',
                    style: AppTextStyles.bodySmall,
                  ),
                )
              : ListView.separated(
                  itemCount: ids.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const Divider(height: 1),
                  itemBuilder: (BuildContext context, int index) {
                    final String uid = ids[index];
                    final UserModel? profile = _profiles[uid];
                    final String handle = profile?.username.trim().isNotEmpty ==
                            true
                        ? profile!.username.trim()
                        : 'cook';
                    return ListTile(
                      title: Text('@$handle', style: AppTextStyles.body),
                      subtitle: Text(uid, style: AppTextStyles.bodySmall),
                      trailing: TextButton(
                        onPressed: () async {
                          final bool ok = await context
                              .read<UserProvider>()
                              .unblockUser(uid);
                          if (!context.mounted) {
                            return;
                          }
                          if (!ok) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Could not unblock.'),
                              ),
                            );
                            return;
                          }
                          await _load();
                        },
                        child: const Text('Unblock'),
                      ),
                    );
                  },
                ),
    );
  }
}
