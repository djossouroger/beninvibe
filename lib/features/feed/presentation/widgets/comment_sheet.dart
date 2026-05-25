import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/auth_gate.dart';

class CommentSheet extends ConsumerStatefulWidget {
  final String videoId;
  const CommentSheet({super.key, required this.videoId});

  @override
  ConsumerState<CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends ConsumerState<CommentSheet> {
  final _ctrl = TextEditingController();
  bool _sending = false;
  String? _replyToCommentId;
  String? _replyToUsername;

  Future<void> _sendComment() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    if (!requireSignedIn(
      context,
      message: 'Connecte-toi pour commenter cette video.',
    )) {
      return;
    }

    setState(() => _sending = true);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() => _sending = false);
      }
      return;
    }
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      final batch = FirebaseFirestore.instance.batch();
      final commentsRef = FirebaseFirestore.instance
          .collection('videos')
          .doc(widget.videoId)
          .collection('comments');
      final commentRef = commentsRef.doc();

      batch.set(commentRef, {
        'uid': user.uid,
        'username': userDoc.data()?['username'] ?? 'User',
        'avatarUrl': userDoc.data()?['avatarUrl'] ?? '',
        'text': text,
        'likesCount': 0,
        'repliesCount': 0,
        'parentCommentId': _replyToCommentId,
        'createdAt': FieldValue.serverTimestamp(),
      });

      batch.update(
        FirebaseFirestore.instance.collection('videos').doc(widget.videoId),
        {'commentsCount': FieldValue.increment(1)},
      );
      if (_replyToCommentId != null) {
        batch.update(commentsRef.doc(_replyToCommentId), {
          'repliesCount': FieldValue.increment(1),
        });
      }

      await batch.commit();
      _ctrl.clear();
      if (mounted) {
        setState(() {
          _replyToCommentId = null;
          _replyToUsername = null;
        });
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Commentaire impossible: $error'),
          backgroundColor: AppTheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _toggleCommentLike(String commentId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      requireSignedIn(
        context,
        message: 'Connecte-toi pour aimer un commentaire.',
      );
      return;
    }

    final likeRef = FirebaseFirestore.instance
        .collection('videos')
        .doc(widget.videoId)
        .collection('comments')
        .doc(commentId)
        .collection('likes')
        .doc(uid);
    final commentRef = FirebaseFirestore.instance
        .collection('videos')
        .doc(widget.videoId)
        .collection('comments')
        .doc(commentId);

    try {
      final existing = await likeRef.get();
      final batch = FirebaseFirestore.instance.batch();
      if (existing.exists) {
        batch.delete(likeRef);
        batch.update(commentRef, {'likesCount': FieldValue.increment(-1)});
      } else {
        batch.set(
          likeRef,
          {'uid': uid, 'createdAt': FieldValue.serverTimestamp()},
        );
        batch.update(commentRef, {'likesCount': FieldValue.increment(1)});
      }
      await batch.commit();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Action impossible: $error'),
          backgroundColor: AppTheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Commentaires',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const Divider(color: Colors.white12),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('videos')
                  .doc(widget.videoId)
                  .collection('comments')
                  .orderBy('createdAt', descending: false)
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Commentaires indisponibles: ${snap.error}',
                        style: const TextStyle(color: AppTheme.error),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppTheme.primary),
                  );
                }

                final allDocs = snap.data!.docs;
                final topLevel = allDocs
                    .where((doc) => doc.data()['parentCommentId'] == null)
                    .toList()
                    .reversed
                    .toList();

                if (topLevel.isEmpty) {
                  return const Center(
                    child: Text(
                      'Sois le premier a commenter',
                      style: TextStyle(color: Colors.white38),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: topLevel.length,
                  itemBuilder: (_, i) {
                    final comment = topLevel[i];
                    final replies = allDocs
                        .where((doc) => doc.data()['parentCommentId'] == comment.id)
                        .toList();

                    return _CommentCard(
                      videoId: widget.videoId,
                      commentId: comment.id,
                      data: comment.data(),
                      replies: replies,
                      currentUid: uid,
                      onLike: () => _toggleCommentLike(comment.id),
                      onReply: () {
                        if (!requireSignedIn(
                          context,
                          message: 'Connecte-toi pour repondre a un commentaire.',
                        )) {
                          return;
                        }
                        setState(() {
                          _replyToCommentId = comment.id;
                          _replyToUsername = comment.data()['username']?.toString();
                        });
                      },
                    );
                  },
                );
              },
            ),
          ),
          if (_replyToUsername != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Reponse a @$_replyToUsername',
                      style: const TextStyle(color: AppTheme.primary),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _replyToCommentId = null;
                        _replyToUsername = null;
                      });
                    },
                    child: const Text('Annuler'),
                  ),
                ],
              ),
            ),
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            color: const Color(0xFF111111),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    readOnly: uid == null,
                    onTap: uid == null
                        ? () => requireSignedIn(
                              context,
                              message: 'Connecte-toi pour participer aux commentaires.',
                            )
                        : null,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: uid == null
                          ? 'Connecte-toi pour commenter...'
                          : _replyToCommentId == null
                              ? 'Ajouter un commentaire...'
                              : 'Ecrire une reponse...',
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: const Color(0xFF252525),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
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
                GestureDetector(
                  onTap: _sending ? null : _sendComment,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.primary, Color(0xFFFF3300)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _sending
                        ? const Padding(
                            padding: EdgeInsets.all(10),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.send, color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentCard extends StatelessWidget {
  final String videoId;
  final String commentId;
  final Map<String, dynamic> data;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> replies;
  final String? currentUid;
  final VoidCallback onLike;
  final VoidCallback onReply;

  const _CommentCard({
    required this.videoId,
    required this.commentId,
    required this.data,
    required this.replies,
    required this.currentUid,
    required this.onLike,
    required this.onReply,
  });

  @override
  Widget build(BuildContext context) {
    final likeDoc = currentUid == null
        ? null
        : FirebaseFirestore.instance
            .collection('videos')
            .doc(videoId)
            .collection('comments')
            .doc(commentId)
            .collection('likes')
            .doc(currentUid);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Builder(
                builder: (_) {
                  final username = (data['username'] ?? '').toString().trim();
                  final avatarInitial =
                      username.isEmpty ? '?' : username[0].toUpperCase();
                  return CircleAvatar(
                    radius: 18,
                    backgroundColor: AppTheme.primary,
                    backgroundImage: (data['avatarUrl'] ?? '').toString().isNotEmpty
                        ? NetworkImage(data['avatarUrl'])
                        : null,
                    child: (data['avatarUrl'] ?? '').toString().isEmpty
                        ? Text(
                            avatarInitial,
                            style: const TextStyle(color: Colors.white),
                          )
                        : null,
                  );
                },
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '@${(data['username'] ?? '').toString().trim().isEmpty ? 'utilisateur' : (data['username'] ?? '').toString().trim()}',
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data['text'] ?? '',
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                          stream: likeDoc?.snapshots(),
                          builder: (context, snap) {
                            final liked = snap.data?.exists == true;
                            return TextButton.icon(
                              onPressed: onLike,
                              icon: Icon(
                                liked ? Icons.favorite : Icons.favorite_border,
                                size: 16,
                                color: liked ? AppTheme.primary : Colors.white70,
                              ),
                              label: Text(
                                '${data['likesCount'] ?? 0}',
                                style: const TextStyle(color: Colors.white70),
                              ),
                            );
                          },
                        ),
                        TextButton(
                          onPressed: onReply,
                          child: Text(
                            'Repondre (${data['repliesCount'] ?? 0})',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (replies.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 46, top: 4),
              child: Column(
                children: replies.map((reply) {
                  final r = reply.data();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Builder(
                          builder: (_) {
                            final replyUsername =
                                (r['username'] ?? '').toString().trim();
                            final replyInitial = replyUsername.isEmpty
                                ? '?'
                                : replyUsername[0].toUpperCase();
                            return CircleAvatar(
                              radius: 14,
                              backgroundColor: AppTheme.primary,
                              backgroundImage:
                                  (r['avatarUrl'] ?? '').toString().isNotEmpty
                                      ? NetworkImage(r['avatarUrl'])
                                      : null,
                              child: (r['avatarUrl'] ?? '').toString().isEmpty
                                  ? Text(
                                      replyInitial,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                      ),
                                    )
                                  : null,
                            );
                          },
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '@${(r['username'] ?? '').toString().trim().isEmpty ? 'utilisateur' : (r['username'] ?? '').toString().trim()}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                r['text'] ?? '',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
