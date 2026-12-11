import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/providers/user_provider.dart';
import '../../recipe/views/cook_profile_screen.dart';
import '../services/message_service.dart';

/// Inbox: Firestore chats for the signed-in user.
class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return Center(
        child: Text('Sign in to see messages.', style: AppTextStyles.bodySmall),
      );
    }

    return StreamBuilder<List<ChatThreadSummary>>(
      stream: MessageService.instance.watchInbox(uid),
      builder: (
        BuildContext context,
        AsyncSnapshot<List<ChatThreadSummary>> snapshot,
      ) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load chats.\nPublish the chats rules in Firestore.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
              ),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final Set<String> blocked = context
            .watch<UserProvider>()
            .currentUser
            .blockedUids
            .toSet();
        final List<ChatThreadSummary> threads =
            (snapshot.data ?? const <ChatThreadSummary>[])
                .where(
                  (ChatThreadSummary thread) =>
                      !blocked.contains(thread.peerId),
                )
                .toList(growable: false);

        if (threads.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No messages yet.\nOpen a cook profile and tap Message.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall,
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
          itemCount: threads.length,
          separatorBuilder: (BuildContext context, int index) =>
              const Divider(height: 1),
          itemBuilder: (BuildContext context, int index) {
            final ChatThreadSummary t = threads[index];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.surfaceMuted,
                child: Text(
                  t.peerName.isEmpty ? '?' : t.peerName[0].toUpperCase(),
                  style: AppTextStyles.body.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              title: Text(t.peerName, style: AppTextStyles.body),
              subtitle: Text(
                t.lastMessage,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySmall.copyWith(
                  fontWeight: t.unread ? FontWeight.w700 : FontWeight.w400,
                  color: t.unread
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
              ),
              trailing: t.unread
                  ? Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFED4956),
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChatThreadScreen(
                      peerName: t.peerName,
                      peerId: t.peerId,
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Chat thread backed by Firestore `chats/{id}/messages`.
class ChatThreadScreen extends StatefulWidget {
  const ChatThreadScreen({
    super.key,
    required this.peerName,
    required this.peerId,
    this.initialPreview,
  });

  final String peerName;
  final String peerId;
  final String? initialPreview;

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _sending = false;
  bool _closed = false;
  String? _sendError;
  String? _markedMessageId;

  @override
  void initState() {
    super.initState();
    final String? myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid != null) {
      MessageService.instance.markRead(myUid: myUid, peerId: widget.peerId);
      _loadBlock(myUid);
    }
  }

  Future<void> _loadBlock(String myUid) async {
    final bool closed = await MessageService.instance.isMessagingClosed(
      myUid: myUid,
      peerId: widget.peerId,
    );
    if (!mounted) {
      return;
    }
    setState(() => _closed = closed);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String text = _input.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    final String? myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null) {
      setState(() => _sendError = 'Sign in to send messages.');
      return;
    }
    if (widget.peerId.isEmpty || widget.peerId == myUid) {
      setState(() => _sendError = 'Cannot message this cook.');
      return;
    }

    final String myName =
        context.read<UserProvider>().currentUser.username.trim().isEmpty
            ? 'Chef'
            : context.read<UserProvider>().currentUser.username.trim();

    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      await MessageService.instance.sendMessage(
        myUid: myUid,
        myName: myName,
        peerId: widget.peerId,
        peerName: widget.peerName,
        text: text,
      );
      _input.clear();
    } on MessageNotAllowed {
      if (mounted) {
        setState(() {
          _closed = true;
          _sendError = "You can't message this cook.";
        });
      }
    } on FirebaseException catch (e) {
      if (!mounted) {
        return;
      }
      if (e.code == 'permission-denied') {
        final bool closed = await MessageService.instance.isMessagingClosed(
          myUid: myUid,
          peerId: widget.peerId,
        );
        if (!mounted) {
          return;
        }
        setState(() {
          _closed = closed;
          _sendError = closed
              ? "You can't message this cook."
              : 'Could not send. Publish chats rules.\n$e';
        });
      } else {
        setState(() => _sendError = 'Could not send. Publish chats rules.\n$e');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sendError = 'Could not send. Publish chats rules.\n$e');
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Widget _peerTitle(BuildContext context) {
    return InkWell(
      onTap: widget.peerId.isEmpty
          ? null
          : () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CookProfileScreen(
                    authorId: widget.peerId,
                    fallbackUsername: widget.peerName,
                  ),
                ),
              );
            },
      child: Text(widget.peerName),
    );
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) {
        return;
      }
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? myUid = FirebaseAuth.instance.currentUser?.uid;
    if (myUid == null) {
      return Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          title: _peerTitle(context),
        ),
        body: const Center(child: Text('Sign in to chat.')),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        title: _peerTitle(context),
      ),
      body: Column(
        children: <Widget>[
          if (_sendError != null)
            Material(
              color: AppColors.swapHighlightLight,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  _sendError!,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.error,
                  ),
                ),
              ),
            ),
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: MessageService.instance.watchMessagesWithPeer(
                myUid,
                widget.peerId,
              ),
              builder: (
                BuildContext context,
                AsyncSnapshot<List<ChatMessage>> snapshot,
              ) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Could not load messages.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  );
                }

                final List<ChatMessage> messages =
                    snapshot.data ?? const <ChatMessage>[];
                if (messages.isNotEmpty) {
                  _scrollToEnd();
                  final String lastId = messages.last.id;
                  if (_markedMessageId != lastId) {
                    _markedMessageId = lastId;
                    MessageService.instance
                        .markRead(myUid: myUid, peerId: widget.peerId);
                  }
                }

                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }

                if (messages.isEmpty) {
                  return Center(
                    child: Text(
                      'Say hi to ${widget.peerName}.\nMessages are saved to Firestore.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall,
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  itemCount: messages.length,
                  itemBuilder: (BuildContext context, int index) {
                    final ChatMessage m = messages[index];
                    final bool fromMe = m.senderId == myUid;
                    return Align(
                      alignment: fromMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
                        ),
                        decoration: BoxDecoration(
                          color: fromMe
                              ? AppColors.primary
                              : AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          m.text,
                          style: AppTextStyles.body.copyWith(
                            color: fromMe
                                ? AppColors.onPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: _closed ||
                      context.watch<UserProvider>().isBlocked(widget.peerId)
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        "You can't message this cook.",
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall,
                      ),
                    )
                  : Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _input,
                      enabled: !_sending,
                      style: AppTextStyles.body,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Message…',
                        filled: true,
                        fillColor: AppColors.cardBackground,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                    ),
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Icon(Icons.send),
                    tooltip: 'Send',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
