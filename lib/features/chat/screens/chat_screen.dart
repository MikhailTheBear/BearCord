import 'dart:ui';
import 'dart:async';
import '../../../main.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../config/app_theme.dart';
import '../../../config/app_localizations.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/message.dart';
import '../../../core/models/room.dart';
import '../../../core/models/user.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/services/live_activity_service.dart';
import '../../../core/services/app_preferences.dart';
import '../../../core/services/app_haptics.dart';
import '../../../core/services/websocket_service.dart';
import 'call_screen.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../rooms/providers/rooms_provider.dart';
import '../providers/chat_provider.dart';
import '../providers/typing_provider.dart';
import '../../settings/screens/group_settings_screen.dart';
import '../widgets/message_bubble.dart';
import '../widgets/message_input.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String code;

  ChatScreen({
    super.key,
    required this.code,
  });

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen>
    with WidgetsBindingObserver {
  final ScrollController _scrollController =
  ScrollController(keepScrollOffset: false);

  final TextEditingController _inputController =
  TextEditingController();

  // ============================================================
  // SOUNDS
  // ============================================================

  final AudioPlayer _sendPlayer = AudioPlayer();
  final AudioPlayer _receivePlayer = AudioPlayer();

  // ============================================================
  // SCROLL STATE
  // ============================================================

  bool _didInitialScroll = false;

  int? _lastHandledMessageId;

  bool _scrollScheduled = false;

  // ============================================================
  // LIVE ACTIVITY
  // ============================================================

  String? _liveActivityID;

  int? _lastLiveActivityMessageID;

  String? _lastLiveActivityContent;

  bool _liveActivitySyncing = false;

  Timer? _typingIdleTimer;
  bool _isTyping = false;
  DateTime _lastTypingSentAt = DateTime.fromMillisecondsSinceEpoch(0);
  Message? _replyingTo;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _didInitialScroll = false;
    _lastHandledMessageId = null;

    WidgetsBinding.instance.addObserver(this);

    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // Обрабатываем сообщения, которые уже загружены в провайдере.
      _handleMessagesChanged(ref.read(chatProvider(widget.code)));

      ref
          .read(chatProvider(widget.code).notifier)
          .markMessagesRead();
    });
  }



  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _typingIdleTimer?.cancel();
    if (_isTyping) {
      ref.read(chatProvider(widget.code).notifier).sendTyping('stop');
      _isTyping = false;
    }
    WidgetsBinding.instance.removeObserver(this);

    _scrollController.removeListener(_onScroll);

    LiveActivityService.stop();

    _sendPlayer.dispose();
    _receivePlayer.dispose();

    _scrollController.dispose();
    _inputController.dispose();

    super.dispose();
  }



  void _showError(String message) {
    if (!mounted) {
      print('⚠️ _showError: widget не mounted');
      return;
    }

    print('✅ Показываем SnackBar: $message');

    // Используем отложенный вызов для гарантии
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        print('⚠️ _showError: widget размонтирован после задержки');
        return;
      }

      try {
        // Используем глобальный ключ из main.dart
        scaffoldMessengerKey.currentState?.hideCurrentSnackBar();

        scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              message,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.red.withValues(alpha: 0.9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            margin: EdgeInsets.all(16),
            duration: Duration(seconds: 4),
          ),
        );

        print('✅ SnackBar показан успешно');
      } catch (e) {
        print('❌ Ошибка при показе SnackBar: $e');
      }
    });
  }

  // ============================================================
  // PLAY SEND SOUND
  // ============================================================

  Future<void> _playSendSound() async {
    try {
      await _sendPlayer.stop();

      await _sendPlayer.play(
        AssetSource('sounds/send.mp3'),
      );
    } catch (e) {
      debugPrint(
        '❌ Send sound error: $e',
      );
    }
  }

  // ============================================================
  // PLAY RECEIVE SOUND
  // ============================================================

  Future<void> _playReceiveSound() async {
    try {
      await _receivePlayer.stop();

      await _receivePlayer.play(
        AssetSource('sounds/receive.mp3'),
      );
    } catch (e) {
      debugPrint(
        '❌ Receive sound error: $e',
      );
    }
  }

  // ============================================================
  // SCROLL LISTENER
  // ============================================================

  void _onScroll() {
    // Зарезервировано для будущей пагинации.
  }

  // ============================================================
  // APP LIFECYCLE
  // ============================================================

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    super.didChangeAppLifecycleState(state);

    if (state != AppLifecycleState.resumed) {
      return;
    }

    if (!mounted) {
      return;
    }

    ref
        .read(
      chatProvider(widget.code).notifier,
    )
        .loadMessages();
  }

  // ============================================================
  // TYPING INDICATOR
  // ============================================================

  void _handleTypingChanged(String value) {
    if (value.trim().isEmpty) {
      _stopTyping();
      return;
    }

    final now = DateTime.now();
    if (!_isTyping || now.difference(_lastTypingSentAt).inMilliseconds >= 2500) {
      _isTyping = true;
      _lastTypingSentAt = now;
      ref.read(chatProvider(widget.code).notifier).sendTyping('start');
    }

    _typingIdleTimer?.cancel();
    _typingIdleTimer = Timer(Duration(seconds: 4), _stopTyping);
  }

  void _stopTyping() {
    _typingIdleTimer?.cancel();
    _typingIdleTimer = null;
    if (!_isTyping) return;
    _isTyping = false;
    ref.read(chatProvider(widget.code).notifier).sendTyping('stop');
  }

  // ============================================================
  // LIVE ACTIVITY
  // ============================================================

  Future<void> _syncLiveActivity(
      ChatState chatState,
      ) async {
    if (!mounted) {
      return;
    }

    if (!AppPreferences.liveActivitiesEnabled) {
      if (_liveActivityID != null) {
        await LiveActivityService.stop();
        _liveActivityID = null;
        _lastLiveActivityMessageID = null;
        _lastLiveActivityContent = null;
      }
      return;
    }

    if (_liveActivitySyncing) {
      return;
    }

    if (chatState.isLoading) {
      return;
    }

    final room = chatState.room;

    if (room == null) {
      return;
    }

    if (chatState.messages.isEmpty) {
      return;
    }

    final message = chatState.messages.last;

    final liveMessage =
    _liveActivityMessage(message);

    if (_lastLiveActivityMessageID == message.id &&
        _lastLiveActivityContent == liveMessage) {
      return;
    }

    _liveActivitySyncing = true;

    try {
      final supported =
      await LiveActivityService.isSupported();

      if (!mounted) {
        return;
      }

      if (!supported) {
        return;
      }

      final avatarURL =
      message.displayAvatar.isNotEmpty
          ? message.displayAvatar
          : null;

      print(
        '🖼️ Live Activity avatarURL: "$avatarURL"',
      );

      if (_liveActivityID == null) {
        print(
          '🏝️ Запускаем BearCord Live Activity...',
        );

        final activityID =
        await LiveActivityService.start(
          chatID: widget.code,
          chatName: room.displayName,
          senderName: message.nick,
          message: liveMessage,
          avatarURL: avatarURL,
        );

        if (!mounted) {
          return;
        }

        if (activityID != null &&
            activityID.isNotEmpty) {
          _liveActivityID = activityID;

          _lastLiveActivityMessageID =
              message.id;

          _lastLiveActivityContent =
              liveMessage;

          print(
            '🏝️ Live Activity запущена: '
                '$activityID',
          );
        }

        return;
      }

      print(
        '🔄 Обновляем BearCord Live Activity...',
      );

      final updated =
      await LiveActivityService.update(
        activityID: _liveActivityID!,
        senderName: message.nick,
        message: liveMessage,
        avatarURL: avatarURL,
      );

      if (!mounted) {
        return;
      }

      if (updated) {
        _lastLiveActivityMessageID =
            message.id;

        _lastLiveActivityContent =
            liveMessage;

        print(
          '✅ Live Activity обновлена',
        );
      }
    } catch (e) {
      print(
        '❌ Live Activity sync error: $e',
      );
    } finally {
      _liveActivitySyncing = false;
    }
  }

  // ============================================================
  // LIVE ACTIVITY MESSAGE
  // ============================================================

  String _liveActivityMessage(
      Message message,
      ) {
    if (message.isDeleted) {
      return 'Сообщение удалено';
    }

    if (message.isGif) {
      return 'GIF';
    }

    if (message.isImage ||
        message.isImageFile) {
      return '📷 Фото';
    }

    if (message.isVideo) {
      return '🎥 Видео';
    }

    if (message.isAudio) {
      return '🎵 Аудио';
    }

    if (message.isFile) {
      final fileName =
          message.fileName?.trim() ?? '';

      if (fileName.isNotEmpty) {
        return '📎 $fileName';
      }

      return '📎 Файл';
    }

    final text =
    message.content.trim();

    if (text.isEmpty) {
      return 'Новое сообщение';
    }

    return text;
  }

  // ============================================================
  // SCROLL TO BOTTOM
  // ============================================================

  void _scrollToBottom({
    bool animated = true,
  }) {
    if (!_scrollController.hasClients) {
      return;
    }

    final position =
        _scrollController.position.maxScrollExtent;

    if (!animated) {
      _scrollController.jumpTo(position);
      return;
    }

    _scrollController.animateTo(
      position,
      duration:
      Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  // ============================================================
  // HANDLE CHAT CHANGES
  // ============================================================

  void _handleMessagesChanged(
      ChatState chatState,
      ) {
    if (!mounted) {
      return;
    }

    if (chatState.isLoading) {
      return;
    }

    if (chatState.messages.isEmpty) {
      return;
    }

    final lastMessage =
        chatState.messages.last;

    // ========================================================
    // INITIAL LOAD
    // ========================================================

    if (!_didInitialScroll) {
      _lastHandledMessageId = lastMessage.id;

      _scheduleScroll(animated: false);

      _didInitialScroll = true;

      return;
    }

    // ========================================================
    // NEW MESSAGE
    // ========================================================

    if (_lastHandledMessageId !=
        lastMessage.id) {
      _lastHandledMessageId =
          lastMessage.id;

      _scheduleScroll(
        animated: true,
      );

      // ------------------------------------------------------
      // RECEIVE SOUND
      // ------------------------------------------------------
      //
      // Если последнее сообщение НЕ наше —
      // значит оно пришло от другого пользователя.
      //
      final currentUserId =
          ref.read(authProvider).user?.id;

      final isMyMessage =
          lastMessage.userId ==
              currentUserId;

      if (!isMyMessage) {
        _playReceiveSound();
      }
    }
  }

  // ============================================================
  // SCHEDULE SCROLL
  // ============================================================

  void _scheduleScroll({required bool animated}) {
    if (_scrollScheduled) return;
    _scrollScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _scrollScheduled = false;
        return;
      }

      await WidgetsBinding.instance.endOfFrame;

      if (!mounted) {
        _scrollScheduled = false;
        return;
      }

      _scrollScheduled = false;

      if (!_scrollController.hasClients) return;

      final position = _scrollController.position;
      if (!position.hasContentDimensions) return;

      final target = position.maxScrollExtent;

      if (animated) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    });
  }

  // ============================================================
  // CHAT MENU
  // ============================================================

  void _showChatMenu() {
    final room = ref
        .read(
      chatProvider(widget.code),
    )
        .room;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor:
      Colors.transparent,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.45,
      ),
      isScrollControlled: true,
      builder: (sheetContext) {
        return _GlassBottomSheet(
          child: SafeArea(
            child: Padding(
              padding:
              EdgeInsets.fromLTRB(
                14,
                8,
                14,
                14,
              ),
              child: Column(
                mainAxisSize:
                MainAxisSize.min,
                children: [
                  if (room?.isSaved == true)
                    _MenuItem(
                      icon: Icons.bookmark_rounded,
                      title: AppStrings.t('saved'),
                      onTap: () => Navigator.pop(sheetContext),
                    ),
                  if (room?.isBotRoom == true)
                    _MenuItem(
                      icon: Icons.smart_toy_rounded,
                      title: AppStrings.t('bot_info'),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        final bot = room?.participant;
                        if (bot != null) {
                          showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
                            title: Text(bot.nick.isNotEmpty ? bot.nick : bot.login),
                            content: Text('@${bot.login}\nID: ${bot.id}'),
                            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppStrings.t('close')))],
                          ));
                        }
                      },
                    ),
                  if (room?.type == 'group' && room?.ownerId == ref.read(authProvider).user?.id)
                    _MenuItem(
                      icon: Icons.settings_rounded,
                      title: AppStrings.t('manage_group'),
                      onTap: () async {
                        Navigator.pop(sheetContext);
                        final changedCode = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => GroupSettingsScreen(
                              room: room!,
                              currentUserId: ref.read(authProvider).user!.id,
                            ),
                          ),
                        );
                        if (!mounted || changedCode == null) return;
                        if (changedCode) {
                          Navigator.pop(context);
                        } else {
                          await ref.read(chatProvider(widget.code).notifier).loadRoomAndMessages();
                        }
                      },
                    ),

                  if (room?.type == 'group')
                    _MenuItem(
                      icon:
                      Icons.exit_to_app_rounded,
                      title:
                      AppStrings.t('leave_chat'),
                      color:
                      AppTheme.error,
                      onTap: () {
                        Navigator.pop(
                          sheetContext,
                        );

                        _showLeaveDialog();
                      },
                    ),

                  if (room?.type == 'dm' && room?.participant != null)
                    _MenuItem(
                      icon: Icons.block_rounded,
                      title: AppStrings.t('block_user'),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _manageBlockFor(room!);
                      },
                    ),

                  if (room?.type == 'dm' || room?.isBotRoom == true)
                    _MenuItem(
                      icon:
                      Icons.cleaning_services_rounded,
                      title:
                      AppStrings.t('clear_history'),
                      color:
                      AppTheme.error,
                      onTap: () {
                        Navigator.pop(
                          sheetContext,
                        );

                        _showClearDialog();
                      },
                    ),

                  if (room?.type == 'dm' || room?.isBotRoom == true)
                    _MenuItem(
                      icon:
                      Icons.delete_forever_rounded,
                      title:
                      AppStrings.t('delete_chat'),
                      color:
                      AppTheme.error,
                      onTap: () {
                        Navigator.pop(
                          sheetContext,
                        );

                        _showDeleteDMDialog();
                      },
                    ),
                  if (room?.isSaved == true)
                    _MenuItem(
                      icon: Icons.cleaning_services_rounded,
                      title: AppStrings.t('clear_saved'),
                      color: AppTheme.error,
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _showClearDialog(saved: true);
                      },
                    ),
                  if (room?.isSaved == true)
                    _MenuItem(
                      icon: Icons.info_outline_rounded,
                      title: AppStrings.t('about_saved'),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
                          title: Text(AppStrings.t('saved')),
                          content: Text(AppStrings.t('saved_note')),
                          actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppStrings.t('close')))],
                        ));
                      },
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showForwardMessageDialog(Message message) async {
    AppHaptics.light();
    final rooms = ref.read(roomsProvider).rooms.where((room) => room.code != widget.code).toList(growable: false);
    if (rooms.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppStrings.t('no_other_chats'))));
      return;
    }
    final search = TextEditingController();
    Room? target;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) {
        final query = search.text.trim().toLowerCase();
        final filtered = rooms.where((room) => room.displayName.toLowerCase().contains(query) || room.code.toLowerCase().contains(query) || (room.participant?.login.toLowerCase().contains(query) ?? false)).toList();
        return Dialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26), side: BorderSide(color: AppTheme.glassBorder)),
          child: SizedBox(width: 420, height: MediaQuery.of(context).size.height * .68, child: Column(children: [
            Padding(padding: EdgeInsets.fromLTRB(20, 18, 12, 8), child: Row(children: [Icon(Icons.forward_rounded, color: AppTheme.primary), SizedBox(width: 10), Expanded(child: Text(AppStrings.t('forward_message'), style: TextStyle(color: AppTheme.textPrimary, fontSize: 18, fontWeight: FontWeight.w800))), IconButton(onPressed: () => Navigator.pop(dialogContext), icon: Icon(Icons.close_rounded))])),
            Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 12), child: TextField(controller: search, onChanged: (_) => refresh(() {}), decoration: InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: AppStrings.t('search_chats'), filled: true))),
            Expanded(child: filtered.isEmpty ? Center(child: Text(AppStrings.t('not_found'), style: TextStyle(color: AppTheme.textMuted))) : ListView.separated(itemCount: filtered.length, separatorBuilder: (_, __) => Divider(height: 1, indent: 72), itemBuilder: (_, index) {
              final room = filtered[index];
              final subtitle = room.isBotRoom ? 'Бот' : room.isSaved ? 'Сохранённое' : room.isGroup ? 'Группа' : 'Личный чат';
              return ListTile(leading: UserAvatar(avatarUrl: room.displayAvatar, name: room.displayName, size: 42), title: Text(room.displayName, maxLines: 1, overflow: TextOverflow.ellipsis), subtitle: Text(subtitle), onTap: () { AppHaptics.selection(); target = room; Navigator.pop(dialogContext); });
            })),
            Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 16), child: SizedBox(width: double.infinity, child: OutlinedButton(onPressed: () => Navigator.pop(dialogContext), child: Text(AppStrings.t('cancel'))))),
          ])),
        );
      }),
    );
    search.dispose();
    if (target == null || !mounted) return;
    final api = ApiClient();
    try {
      await api.sendMessage(target!.code, message.content, type: message.type, fileUrl: message.fileUrl, fileName: message.fileName, fileSize: message.fileSize);
      AppHaptics.success();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Переслано в ${target!.displayName}')));
    } catch (error) {
      AppHaptics.error();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось переслать сообщение: $error')));
    } finally { api.dispose(); }
  }

  Future<void> _manageBlockFor(Room room) async {
    final peer = room.participant;
    if (peer == null) return;

    bool blockedByMe;
    try {
      blockedByMe = await ref
          .read(chatProvider(widget.code).notifier)
          .isUserBlockedByMe(peer.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось проверить блокировку: $error')),
        );
      }
      return;
    }

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(blockedByMe ? 'Разблокировать пользователя?' : 'Заблокировать пользователя?'),
        content: Text(
          blockedByMe
              ? 'Сообщения от ${peer.nick} снова смогут приходить.'
              : '${peer.nick} не сможет отправлять тебе сообщения в личном чате.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppStrings.t('cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: blockedByMe ? AppTheme.primary : AppTheme.error,
              foregroundColor: blockedByMe ? Colors.black : Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(blockedByMe ? 'Разблокировать' : 'Заблокировать'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final notifier = ref.read(chatProvider(widget.code).notifier);
      if (blockedByMe) {
        await notifier.unblockUser(peer.id);
      } else {
        await notifier.blockUser(peer.id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(blockedByMe ? 'Пользователь разблокирован' : 'Пользователь заблокирован'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось изменить блокировку: $error')),
      );
    }
  }

  // ============================================================
  // LEAVE CHAT
  // ============================================================

  void _showLeaveDialog() {
    showDialog<void>(
      context: context,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.55,
      ),
      builder: (dialogContext) {
        return _ConfirmDialog(
          icon:
          Icons.exit_to_app_rounded,
          title:
          'Выйти из чата?',
          message:
          'Вы перестанете получать сообщения из этого чата.',
          confirmText:
          'Выйти',
          confirmColor:
          AppTheme.error,
          onConfirm: () async {
            Navigator.pop(
              dialogContext,
            );

            try {
              await ref
                  .read(
                roomsProvider.notifier,
              )
                  .leaveRoom(
                widget.code,
              );
            } catch (e) {
              if (!mounted) {
                return;
              }

              ScaffoldMessenger.of(
                context,
              ).showSnackBar(
                SnackBar(
                  content:
                  Text(
                    'Не удалось выйти: $e',
                  ),
                  backgroundColor:
                  AppTheme.error,
                ),
              );

              return;
            }

            if (!mounted) {
              return;
            }

            await LiveActivityService.stop();

            _liveActivityID = null;

            Navigator.popUntil(
              context,
                  (route) => route.isFirst,
            );

            Navigator.pushReplacementNamed(
              context,
              '/rooms',
            );
          },
        );
      },
    );
  }

  // ============================================================
  // CLEAR CHAT
  // ============================================================

  void _showClearDialog({bool saved = false}) {
    showDialog<void>(
      context: context,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.55,
      ),
      builder: (dialogContext) {
        return _ConfirmDialog(
          icon:
          Icons.cleaning_services_rounded,
          title: saved ? 'Очистить Сохранённое?' : 'Очистить переписку?',
          message: saved
              ? 'Все сохранённые заметки и пересланные сообщения будут удалены безвозвратно.'
              : 'Все сообщения будут удалены безвозвратно.',
          confirmText: saved ? 'Очистить всё' : 'Очистить',
          confirmColor:
          AppTheme.error,
          onConfirm: () async {
            Navigator.pop(
              dialogContext,
            );

            try {
              await ref
                  .read(
                chatProvider(
                  widget.code,
                ).notifier,
              )
                  .clearMessages();

              if (!mounted) {
                return;
              }

              _lastHandledMessageId = null;
              _didInitialScroll = false;

              ScaffoldMessenger.of(
                context,
              ).showSnackBar(
                SnackBar(
                  content:
                  Text(
                    'Переписка очищена',
                  ),
                  backgroundColor:
                  AppTheme.success,
                ),
              );
            } catch (e) {
              if (!mounted) {
                return;
              }

              ScaffoldMessenger.of(
                context,
              ).showSnackBar(
                SnackBar(
                  content:
                  Text(
                    'Не удалось очистить переписку: $e',
                  ),
                  backgroundColor:
                  AppTheme.error,
                ),
              );
            }
          },
        );
      },
    );
  }

  // ============================================================
  // DELETE DM
  // ============================================================

  void _showDeleteDMDialog() {
    showDialog<void>(
      context: context,
      barrierColor:
      Colors.black.withValues(
        alpha: 0.55,
      ),
      builder: (dialogContext) {
        return _ConfirmDialog(
          icon:
          Icons.delete_forever_rounded,
          title:
          'Удалить и закрыть чат?',
          message:
          'Чат будет полностью удалён, включая все сообщения.',
          confirmText:
          'Удалить',
          confirmColor:
          AppTheme.error,
          onConfirm: () async {
            Navigator.pop(
              dialogContext,
            );

            try {
              await ref
                  .read(
                roomsProvider.notifier,
              )
                  .deleteRoom(
                widget.code,
              );
            } catch (e) {
              if (!mounted) {
                return;
              }

              ScaffoldMessenger.of(
                context,
              ).showSnackBar(
                SnackBar(
                  content:
                  Text(
                    'Не удалось удалить чат: $e',
                  ),
                  backgroundColor:
                  AppTheme.error,
                ),
              );

              return;
            }

            if (!mounted) {
              return;
            }

            await LiveActivityService.stop();

            _liveActivityID = null;

            Navigator.popUntil(
              context,
                  (route) => route.isFirst,
            );

            Navigator.pushReplacementNamed(
              context,
              '/rooms',
            );
          },
        );
      },
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    final authState =
    ref.watch(authProvider);

    final chatState =
    ref.watch(
      chatProvider(widget.code),
    );
    final typingNick = ref.watch(typingStatusProvider)[widget.code];

    ref.listen<ChatState>(
      chatProvider(widget.code),
          (previous, next) {
        _handleMessagesChanged(next);

        _syncLiveActivity(next);
      },
    );

    final currentUser =
        authState.user;

    final room =
        chatState.room;

    final chatName =
        room?.displayName ??
            'Загрузка...';

    final chatAvatar =
        room?.displayAvatar;

    final isDm = room?.isDm ?? false;
    final isBotRoom = room?.isBotRoom == true || room?.participant?.isBot == true;
    final isSavedRoom = room?.isSaved ?? false;

    final isOnline =
        room?.isOnline ?? false;

    return Scaffold(
      extendBodyBehindAppBar:
      true,
      resizeToAvoidBottomInset:
      true,
      backgroundColor:
      Theme.of(context).scaffoldBackgroundColor,

      appBar:
      _buildAppBar(
        chatName:
        chatName,
        chatAvatar:
        chatAvatar,
        isDm: isDm,
        isBotRoom: isBotRoom,
        isSavedRoom: isSavedRoom,
        isOnline:
        isOnline,
        room: room,
        currentUser: currentUser,
      ),



      body: Stack(
        children: [
          _AeroBackground(),

          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child:
                  _buildMessageArea(
                    chatState:
                    chatState,
                    currentUserId:
                    currentUser?.id,
                  ),
                ),

                if (typingNick != null && typingNick.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(18, 4, 18, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '$typingNick печатает…',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ),
                if (_replyingTo != null)
                  Container(
                    margin: EdgeInsets.fromLTRB(12, 4, 12, 8),
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceLight,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: AppTheme.primary.withValues(alpha: 0.35)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.reply_rounded, color: AppTheme.primary, size: 18),
                        SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Ответ ${_replyingTo!.nick}',
                                style: TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                _replyingTo!.content.isNotEmpty
                                    ? _replyingTo!.content
                                    : (_replyingTo!.fileName ?? 'Вложение'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(() => _replyingTo = null),
                          icon: Icon(Icons.close_rounded, size: 18),
                        ),
                      ],
                    ),
                  ),
                MessageInput(
                  controller: _inputController,
                  onTypingChanged: _handleTypingChanged,

                  // ==================================================
                  // SEND MESSAGE
                  // ==================================================

                  onSend: (text) async {
                    print('🔵 Отправляем сообщение: "$text"');

                    final result = await ref
                        .read(chatProvider(widget.code).notifier)
                        .sendMessage(
                          text,
                          repliedTo: _replyingTo?.id,
                        );

                    if (result) {
                      if (mounted) setState(() => _replyingTo = null);
                      print('✅ Сообщение отправлено');
                      await _playSendSound();
                    } else {
                      print('❌ Ошибка при отправке сообщения');
                      final errorState = ref.read(chatProvider(widget.code));
                      final error = errorState.error ?? 'Неизвестная ошибка';
                      _showError('Произошла ошибка: $error');
                      AppHaptics.error();
                    }
                  },

                  // ==================================================
                  // SEND GIF
                  // ==================================================

                  onSendGif: (gifUrl) async {
                    print('🔵 Отправляем GIF: "$gifUrl"');

                    final result = await ref
                        .read(chatProvider(widget.code).notifier)
                        .sendGif(
                          gifUrl,
                          repliedTo: _replyingTo?.id,
                        );

                    if (result) {
                      if (mounted) setState(() => _replyingTo = null);
                      print('✅ GIF отправлен');
                      await _playSendSound();
                    } else {
                      print('❌ Ошибка при отправке GIF');
                      final errorState = ref.read(chatProvider(widget.code));
                      final error = errorState.error ?? 'Неизвестная ошибка';
                      _showError('Произошла ошибка: $error');
                    }
                  },

                  // ==================================================
                  // SEND FILE
                  // ==================================================

                  onSendFile: (filePath) async {
                    print('🔵 Отправляем файл: "$filePath"');

                    final result = await ref
                        .read(chatProvider(widget.code).notifier)
                        .sendFile(
                          filePath,
                          repliedTo: _replyingTo?.id,
                        );

                    if (result) {
                      if (mounted) setState(() => _replyingTo = null);
                      print('✅ Файл отправлен');
                      await _playSendSound();
                    } else {
                      print('❌ Ошибка при отправке файла');
                      final errorState = ref.read(chatProvider(widget.code));
                      final error = errorState.error ?? 'Неизвестная ошибка';
                      _showError('Произошла ошибка: $error');
                    }
                  },

                  roomCode: widget.code,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startDirectCall(Room room, String media, User currentUser) async {
    final peer = room.participant;
    if (peer == null || peer.isBot) return;
    final callId = '${currentUser.id}-${DateTime.now().microsecondsSinceEpoch}';
    await Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => DirectCallScreen(
        currentUserId: currentUser.id,
        peerId: peer.id,
        peerName: peer.nick.isNotEmpty ? peer.nick : peer.login,
        peerAvatar: peer.avatar,
        callId: callId,
        media: media,
        incoming: false,
        callerName: currentUser.nick,
        callerAvatar: currentUser.avatar,
      ),
    ));
  }

  Future<void> _startGroupCall(Room room, {required bool video}) async {
    await Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => GroupCallScreen(
        roomCode: room.code,
        roomName: room.displayName,
        video: video,
      ),
    ));
  }

  String _lastSeenLabel(String? value) {
    final participant = ref.read(chatProvider(widget.code)).room?.participant;
    if (participant?.status == 'away') return AppStrings.t('away');
    if (participant?.status == 'dnd') return AppStrings.t('dnd');
    if (value == null || value.trim().isEmpty) return AppStrings.t('offline');
    final parsed = DateTime.tryParse(value)?.toLocal();
    if (parsed == null) return AppStrings.t('offline');
    final now = DateTime.now();
    final sameDay = parsed.year == now.year && parsed.month == now.month && parsed.day == now.day;
    final todayDate = DateTime(now.year, now.month, now.day);
    final parsedDate = DateTime(parsed.year, parsed.month, parsed.day);
    final daysAgo = todayDate.difference(parsedDate).inDays;
    final yesterday = daysAgo == 1;
    final time = DateFormat('HH:mm').format(parsed);
    if (sameDay) return '${AppStrings.t('last_seen_today')} $time';
    if (yesterday) return '${AppStrings.t('last_seen_yesterday')} $time';
    return '${AppStrings.t('last_seen_at')} ${DateFormat('dd.MM.yyyy HH:mm').format(parsed)}';
  }

  // ============================================================
  // APP BAR
  // ============================================================

  PreferredSizeWidget _buildAppBar({
    required String chatName,
    required String? chatAvatar,
    required bool isDm,
    required bool isBotRoom,
    required bool isSavedRoom,
    required bool isOnline,
    required Room? room,
    required User? currentUser,
  }) {
    return PreferredSize(
      preferredSize:
      Size.fromHeight(78),

      child: ClipRect(
        child: BackdropFilter(
          filter:
          ImageFilter.blur(
            sigmaX: 22,
            sigmaY: 22,
          ),

          child: Container(
            decoration:
            BoxDecoration(
              color: Theme.of(context).colorScheme.surface.withValues(alpha: .88),

              border:
              Border(
                bottom:
                BorderSide(
                  color: AppTheme.glassBorderStrong,
                ),
              ),
            ),

            child: SafeArea(
              bottom: false,

              child: AppBar(
                elevation: 0,
                scrolledUnderElevation: 0,
                backgroundColor:
                Colors.transparent,
                surfaceTintColor:
                Colors.transparent,

                titleSpacing: 4,

                title: Row(
                  children: [
                    Hero(
                      tag:
                      'chat-avatar-${widget.code}',

                      child:
                      UserAvatar(
                        avatarUrl:
                        chatAvatar,
                        name:
                        chatName,
                        size:
                        44,
                        isOnline:
                        isOnline && !isBotRoom,
                      ),
                    ),

                    SizedBox(
                      width: 11,
                    ),

                    Expanded(
                      child:
                      Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        mainAxisSize:
                        MainAxisSize.min,
                        children: [
                          Text(
                            chatName,
                            maxLines: 1,
                            overflow:
                            TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize:
                              16,
                              fontWeight:
                              FontWeight.w700,
                            ),
                          ),

                          SizedBox(
                            height: 4,
                          ),

                          Row(
                            children: [
                              if (isDm && !isBotRoom) ...[
                                AnimatedContainer(
                                  duration:
                                  Duration(
                                    milliseconds: 250,
                                  ),
                                  width: 7,
                                  height: 7,
                                  margin:
                                  EdgeInsets.only(
                                    right: 6,
                                  ),
                                  decoration:
                                  BoxDecoration(
                                    color:
                                    isOnline
                                        ? AppTheme.online
                                        : AppTheme.offline,
                                    shape:
                                    BoxShape.circle,
                                  ),
                                ),

                                Text(
                                  isOnline
                                      ? AppStrings.t('online')
                                      : _lastSeenLabel(room?.participant?.lastSeen),
                                  style:
                                  TextStyle(
                                    color:
                                    isOnline
                                        ? AppTheme.online
                                        : AppTheme.textMuted,
                                    fontSize:
                                    11,
                                    fontWeight:
                                    FontWeight.w500,
                                  ),
                                ),
                              ] else if (isBotRoom) ...[
                                Icon(Icons.smart_toy_rounded, size: 13, color: AppTheme.primary),
                                SizedBox(width: 5),
                                Text(AppStrings.t('bot_chat'), style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w500)),
                              ] else if (isSavedRoom) ...[
                                Icon(Icons.bookmark_rounded, size: 13, color: AppTheme.primary),
                                SizedBox(width: 5),
                                Text(AppStrings.t('saved_space'), style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w500)),
                              ] else ...[
                                Icon(Icons.groups_rounded, size: 13, color: AppTheme.textMuted),
                                SizedBox(width: 5),
                                Text(AppStrings.t('group_chat'), style: TextStyle(color: AppTheme.textMuted, fontSize: 11, fontWeight: FontWeight.w500)),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                actions: [
                  if (isDm && !isBotRoom && room?.participant != null && currentUser != null) ...[
                    _GlassIconButton(
                      icon: Icons.call_rounded,
                      onPressed: () => _startDirectCall(room!, 'audio', currentUser!),
                    ),
                    const SizedBox(width: 3),
                    _GlassIconButton(
                      icon: Icons.videocam_rounded,
                      onPressed: () => _startDirectCall(room!, 'video', currentUser!),
                    ),
                  ] else if (room?.isGroup == true) ...[
                    _GlassIconButton(
                      icon: Icons.headset_mic_rounded,
                      onPressed: () => _startGroupCall(room!, video: false),
                    ),
                    const SizedBox(width: 3),
                    _GlassIconButton(
                      icon: Icons.video_call_rounded,
                      onPressed: () => _startGroupCall(room!, video: true),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.only(right: 8, left: 3),
                    child: _GlassIconButton(
                      icon: Icons.more_horiz_rounded,
                      onPressed: _showChatMenu,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // MESSAGE AREA
  // ============================================================

  Widget _buildMessageArea({
    required ChatState chatState,
    required int? currentUserId,
  }) {
    if (chatState.isLoading &&
        chatState.messages.isEmpty) {
      return Center(
        child:
        _GlassLoading(),
      );
    }

    if (chatState.error != null &&
        chatState.messages.isEmpty) {
      return _ErrorState(
        message:
        chatState.error!,
        onRetry: () {
          ref
              .read(
            chatProvider(
              widget.code,
            ).notifier,
          )
              .loadMessages();
        },
      );
    }

    if (chatState.messages.isEmpty) {
      return _EmptyChatState();
    }

    return ListView.builder(
      controller: _scrollController,

      physics:
      BouncingScrollPhysics(),

      padding:
      EdgeInsets.fromLTRB(
        12,
        96,
        12,
        20,
      ),

      itemCount:
      chatState.messages.length,

      itemBuilder:
          (
          context,
          index,
          ) {
        final message =
        chatState.messages[index];

        final isMyMessage =
            message.userId == currentUserId;
        final rawPeerReadAt = chatState.peerLastReadAt;
        final peerReadAt = rawPeerReadAt == null
            ? null
            : DateTime.tryParse(rawPeerReadAt.replaceFirst(' ', 'T'));
        final isMessageRead = chatState.room?.isDm == true &&
            isMyMessage &&
            peerReadAt != null &&
            !message.createdAt.isAfter(peerReadAt);

        Message? repliedMessage;
        if (message.repliedTo != null) {
          for (final candidate in chatState.messages) {
            if (candidate.id == message.repliedTo) {
              repliedMessage = candidate;
              break;
            }
          }
        }

        return Padding(
          padding:
          EdgeInsets.only(
            bottom: 6,
          ),

          child:
          MessageBubble(
            message: message,
            repliedMessage: repliedMessage,

            isMy:
            isMyMessage,
            showReadStatus: chatState.room?.isDm == true,
            isRead: isMessageRead,

            onEdit:
                (newText) {
              ref
                  .read(
                chatProvider(
                  widget.code,
                ).notifier,
              )
                  .editMessage(
                message.id,
                newText,
              );
            },

            onDelete: () {
              ref
                  .read(
                chatProvider(
                  widget.code,
                ).notifier,
              )
                  .deleteMessage(
                message.id,
              );
            },

            onReply: () {
              setState(() => _replyingTo = message);
            },
            onForward: () => _showForwardMessageDialog(message),
            onReaction: (reaction) {
              AppHaptics.selection();
              if (currentUserId == null) {
                return;
              }

              ref
                  .read(
                chatProvider(widget.code).notifier,
              )
                  .toggleReaction(
                message.id,
                reaction,
                currentUserId!,
              );
            },
          ),
        );
      },
    );
  }
}

// ============================================================
// AERO BACKGROUND
// ============================================================

class _AeroBackground
    extends StatelessWidget {
  _AeroBackground();

  @override
  Widget build(
      BuildContext context,
      ) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: 100,
            left: -100,
            child:
            _GlowOrb(
              size: 240,
              color:
              AppTheme.primary,
              opacity:
              0.055,
            ),
          ),

          Positioned(
            top: 420,
            right: -130,
            child:
            _GlowOrb(
              size: 300,
              color:
              Colors.white,
              opacity:
              0.025,
            ),
          ),

          Positioned(
            bottom: -140,
            left: 40,
            child:
            _GlowOrb(
              size: 280,
              color:
              AppTheme.primary,
              opacity:
              0.035,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowOrb
    extends StatelessWidget {
  final double size;
  final Color color;
  final double opacity;

  _GlowOrb({
    required this.size,
    required this.color,
    required this.opacity,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return ImageFiltered(
      imageFilter:
      ImageFilter.blur(
        sigmaX: 55,
        sigmaY: 55,
      ),

      child: Container(
        width: size,
        height: size,

        decoration:
        BoxDecoration(
          color:
          color.withValues(
            alpha: opacity,
          ),
          shape:
          BoxShape.circle,
        ),
      ),
    );
  }
}

// ============================================================
// GLASS BOTTOM SHEET
// ============================================================

class _GlassBottomSheet
    extends StatelessWidget {
  final Widget child;

  _GlassBottomSheet({
    required this.child,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return ClipRRect(
      borderRadius:
      BorderRadius.vertical(
        top:
        Radius.circular(30),
      ),

      child:
      BackdropFilter(
        filter:
        ImageFilter.blur(
          sigmaX: 25,
          sigmaY: 25,
        ),

        child: Container(
          decoration:
          BoxDecoration(
            color:
            AppTheme.surface
                .withValues(
              alpha: 0.82,
            ),

            border:
            Border(
              top:
              BorderSide(
                color: AppTheme.glassBorderStrong,
              ),
            ),
          ),

          child:
          child,
        ),
      ),
    );
  }
}

// ============================================================
// GLASS ICON BUTTON
// ============================================================

class _GlassIconButton
    extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  _GlassIconButton({
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        15,
      ),

      child:
      BackdropFilter(
        filter:
        ImageFilter.blur(
          sigmaX: 12,
          sigmaY: 12,
        ),

        child: Material(
          color: AppTheme.glassLight,

          child:
          InkWell(
            onTap:
            onPressed,

            borderRadius:
            BorderRadius.circular(
              15,
            ),

            child:
            SizedBox(
              width: 44,
              height: 44,

              child:
              Icon(
                icon,
                color:
                AppTheme.textPrimary,
                size:
                24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// MENU ITEM
// ============================================================

class _MenuItem
    extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  _MenuItem({
    required this.icon,
    required this.title,
    Color? color,
    required this.onTap,
  }) : color = color ?? AppTheme.textPrimary;

  @override
  Widget build(
      BuildContext context,
      ) {
    return Padding(
      padding:
      EdgeInsets.symmetric(
        vertical: 4,
      ),

      child:
      ClipRRect(
        borderRadius:
        BorderRadius.circular(
          18,
        ),

        child: Material(
          color:
          Colors.white
              .withValues(
            alpha: 0.045,
          ),

          child:
          InkWell(
            onTap: () { AppHaptics.selection(); onTap(); },

            borderRadius:
            BorderRadius.circular(
              18,
            ),

            child:
            Padding(
              padding:
              EdgeInsets.all(
                10,
              ),

              child:
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,

                    decoration:
                    BoxDecoration(
                      color:
                      color.withValues(
                        alpha: 0.12,
                      ),

                      borderRadius:
                      BorderRadius.circular(
                        14,
                      ),

                      border:
                      Border.all(
                        color:
                        color.withValues(
                          alpha: 0.10,
                        ),
                      ),
                    ),

                    child:
                    Icon(
                      icon,
                      color:
                      color,
                      size:
                      22,
                    ),
                  ),

                  SizedBox(
                    width: 14,
                  ),

                  Expanded(
                    child:
                    Text(
                      title,
                      style:
                      TextStyle(
                        color:
                        color,
                        fontSize:
                        15,
                        fontWeight:
                        FontWeight.w600,
                      ),
                    ),
                  ),

                  Icon(
                    Icons
                        .chevron_right_rounded,
                    color:
                    color.withValues(
                      alpha: 0.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// CONFIRM DIALOG
// ============================================================

class _ConfirmDialog
    extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String confirmText;
  final Color confirmColor;
  final VoidCallback onConfirm;

  _ConfirmDialog({
    required this.icon,
    required this.title,
    required this.message,
    required this.confirmText,
    required this.confirmColor,
    required this.onConfirm,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Dialog(
      backgroundColor:
      Colors.transparent,

      insetPadding:
      EdgeInsets.symmetric(
        horizontal: 24,
      ),

      child:
      ClipRRect(
        borderRadius:
        BorderRadius.circular(
          28,
        ),

        child:
        BackdropFilter(
          filter:
          ImageFilter.blur(
            sigmaX: 25,
            sigmaY: 25,
          ),

          child: Container(
            padding:
            EdgeInsets.all(
              22,
            ),

            decoration:
            BoxDecoration(
              color:
              AppTheme.surface
                  .withValues(
                alpha: 0.88,
              ),

              borderRadius:
              BorderRadius.circular(
                28,
              ),

              border:
              Border.all(
                color: AppTheme.glassBorderStrong,
              ),

              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: AppTheme.isLight ? .08 : .35),
                  blurRadius:
                  40,
                  spreadRadius:
                  2,
                ),
              ],
            ),

            child:
            Column(
              mainAxisSize:
              MainAxisSize.min,

              children: [
                Container(
                  width: 64,
                  height: 64,

                  decoration:
                  BoxDecoration(
                    color:
                    confirmColor
                        .withValues(
                      alpha: 0.12,
                    ),

                    shape:
                    BoxShape.circle,

                    border:
                    Border.all(
                      color:
                      confirmColor
                          .withValues(
                        alpha: 0.12,
                      ),
                    ),
                  ),

                  child:
                  Icon(
                    icon,
                    color:
                    confirmColor,
                    size:
                    30,
                  ),
                ),

                SizedBox(
                  height: 18,
                ),

                Text(
                  title,
                  textAlign:
                  TextAlign.center,

                  style:
                  TextStyle(
                    color:
                    AppTheme.textPrimary,
                    fontSize:
                    19,
                    fontWeight:
                    FontWeight.w700,
                  ),
                ),

                SizedBox(
                  height: 10,
                ),

                Text(
                  message,
                  textAlign:
                  TextAlign.center,

                  style:
                  TextStyle(
                    color:
                    AppTheme.textSecondary,
                    fontSize:
                    14,
                    height:
                    1.45,
                  ),
                ),

                SizedBox(
                  height: 22,
                ),

                Row(
                  children: [
                    Expanded(
                      child:
                      _DialogButton(
                        text:
                        'Отмена',
                        onPressed: () {
                          Navigator.pop(
                            context,
                          );
                        },
                      ),
                    ),

                    SizedBox(
                      width: 10,
                    ),

                    Expanded(
                      child:
                      _DialogButton(
                        text:
                        confirmText,
                        color:
                        confirmColor,
                        onPressed:
                        onConfirm,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// DIALOG BUTTON
// ============================================================

class _DialogButton
    extends StatelessWidget {
  final String text;
  final Color? color;
  final VoidCallback onPressed;

  _DialogButton({
    required this.text,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    final buttonColor =
        color ?? Colors.white;

    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        15,
      ),

      child:
      Material(
        color:
        color != null
            ? color!.withValues(
          alpha: 0.14,
        )
            : Colors.white
            .withValues(
          alpha: 0.06,
        ),

        child:
        InkWell(
          onTap:
          onPressed,

          child:
          SizedBox(
            height: 48,

            child:
            Center(
              child:
              Text(
                text,

                style:
                TextStyle(
                  color:
                  buttonColor,
                  fontSize:
                  14,
                  fontWeight:
                  FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// LOADING
// ============================================================

class _GlassLoading
    extends StatelessWidget {
  _GlassLoading();

  @override
  Widget build(
      BuildContext context,
      ) {
    return ClipRRect(
      borderRadius:
      BorderRadius.circular(
        22,
      ),

      child:
      BackdropFilter(
        filter:
        ImageFilter.blur(
          sigmaX: 15,
          sigmaY: 15,
        ),

        child: Container(
          width: 72,
          height: 72,

          decoration:
          BoxDecoration(
            color: AppTheme.glassLight,

            borderRadius:
            BorderRadius.circular(
              22,
            ),

            border:
            Border.all(
              color:
              Colors.white
                  .withValues(
                alpha: 0.08,
              ),
            ),
          ),

          child:
          Center(
            child:
            SizedBox(
              width: 26,
              height: 26,

              child:
              CircularProgressIndicator(
                strokeWidth:
                2.5,
                color:
                AppTheme.primary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// EMPTY CHAT
// ============================================================

class _EmptyChatState
    extends StatelessWidget {
  _EmptyChatState();

  @override
  Widget build(
      BuildContext context,
      ) {
    return Center(
      child:
      SingleChildScrollView(
        padding:
        EdgeInsets.symmetric(
          horizontal: 32,
          vertical: 100,
        ),

        child:
        Column(
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [
            ClipRRect(
              borderRadius:
              BorderRadius.circular(
                30,
              ),

              child:
              BackdropFilter(
                filter:
                ImageFilter.blur(
                  sigmaX: 15,
                  sigmaY: 15,
                ),

                child:
                Container(
                  width: 96,
                  height: 96,

                  decoration:
                  BoxDecoration(
                    color:
                    AppTheme.primary
                        .withValues(
                      alpha: 0.08,
                    ),

                    shape:
                    BoxShape.circle,

                    border:
                    Border.all(
                      color:
                      AppTheme.primary
                          .withValues(
                        alpha: 0.12,
                      ),
                    ),

                    boxShadow: [
                      BoxShadow(
                        color:
                        AppTheme.primary
                            .withValues(
                          alpha: 0.08,
                        ),
                        blurRadius:
                        30,
                      ),
                    ],
                  ),

                  child:
                  Icon(
                    Icons
                        .chat_bubble_outline_rounded,
                    size:
                    42,
                    color:
                    AppTheme.primary,
                  ),
                ),
              ),
            ),

            SizedBox(
              height: 26,
            ),

            Text(
              'Пока здесь тихо',
              textAlign:
              TextAlign.center,

              style:
              TextStyle(
                color:
                AppTheme.textPrimary,
                fontSize:
                21,
                fontWeight:
                FontWeight.w700,
              ),
            ),

            SizedBox(
              height: 9,
            ),

            Text(
              'Напишите первое сообщение\n'
                  'и начните общение 🐻',
              textAlign:
              TextAlign.center,

              style:
              TextStyle(
                color:
                AppTheme.textMuted,
                fontSize:
                14,
                height:
                1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// ERROR
// ============================================================

class _ErrorState
    extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  _ErrorState({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Center(
      child:
      SingleChildScrollView(
        padding:
        EdgeInsets.all(
          32,
        ),

        child:
        Column(
          mainAxisAlignment:
          MainAxisAlignment.center,

          children: [
            ClipRRect(
              borderRadius:
              BorderRadius.circular(
                26,
              ),

              child:
              BackdropFilter(
                filter:
                ImageFilter.blur(
                  sigmaX: 15,
                  sigmaY: 15,
                ),

                child:
                Container(
                  width: 82,
                  height: 82,

                  decoration:
                  BoxDecoration(
                    color:
                    AppTheme.error
                        .withValues(
                      alpha: 0.09,
                    ),

                    shape:
                    BoxShape.circle,

                    border:
                    Border.all(
                      color:
                      AppTheme.error
                          .withValues(
                        alpha: 0.12,
                      ),
                    ),
                  ),

                  child:
                  Icon(
                    Icons
                        .cloud_off_rounded,
                    size:
                    38,
                    color:
                    AppTheme.error,
                  ),
                ),
              ),
            ),

            SizedBox(
              height: 22,
            ),

            Text(
              'Не удалось загрузить чат',
              textAlign:
              TextAlign.center,

              style:
              TextStyle(
                color:
                AppTheme.textPrimary,
                fontSize:
                18,
                fontWeight:
                FontWeight.w700,
              ),
            ),

            SizedBox(
              height: 9,
            ),

            Text(
              message,
              textAlign:
              TextAlign.center,

              style:
              TextStyle(
                color:
                AppTheme.textMuted,
                fontSize:
                13,
                height:
                1.4,
              ),
            ),

            SizedBox(
              height: 22,
            ),

            ClipRRect(
              borderRadius:
              BorderRadius.circular(
                16,
              ),

              child:
              Material(
                color:
                AppTheme.primary
                    .withValues(
                  alpha: 0.12,
                ),

                child:
                InkWell(
                  onTap:
                  onRetry,

                  child:
                  Padding(
                    padding:
                    EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 13,
                    ),

                    child:
                    Row(
                      mainAxisSize:
                      MainAxisSize.min,

                      children: [
                        Icon(
                          Icons
                              .refresh_rounded,
                          color:
                          AppTheme.primary,
                          size:
                          20,
                        ),

                        SizedBox(
                          width: 8,
                        ),

                        Text(
                          'Повторить',
                          style:
                          TextStyle(
                            color:
                            AppTheme.primary,
                            fontWeight:
                            FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}