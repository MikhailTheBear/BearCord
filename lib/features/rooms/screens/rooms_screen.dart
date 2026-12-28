// lib/features/rooms/screens/rooms_screen.dart

import 'dart:async';
import 'dart:ui';

import 'package:bearcord/features/profile/screens/edit_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/app_localizations.dart';
import '../../../config/app_theme.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/room.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/services/app_haptics.dart';
import '../../../core/services/live_activity_service.dart';
import '../../../core/services/update_service.dart';
import '../../../core/services/websocket_service.dart';
import '../../../core/utils/media_url.dart';
import '../../chat/providers/typing_provider.dart';
import '../../chat/screens/call_screen.dart';
import '../../chat/screens/chat_screen.dart';
import '../../settings/screens/bots_screen.dart';
import '../../settings/screens/settings_screen.dart';
import '../providers/rooms_provider.dart';
import '../widgets/room_item.dart';

class RoomsScreen extends ConsumerStatefulWidget {
  RoomsScreen({super.key});

  @override
  ConsumerState<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends ConsumerState<RoomsScreen> {
  final TextEditingController _roomCodeController = TextEditingController();
  final TextEditingController _dmTargetController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _roomFilter = 'all';
  String? _activeRoomCode;

  final WebSocketService _webSocketService = WebSocketService.instance;
  String? _shownIncomingCallId;

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() {
      final query = _searchController.text.trim().toLowerCase();
      if (query != _searchQuery && mounted) {
        setState(() => _searchQuery = query);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final notifier = ref.read(roomsProvider.notifier);
      notifier.loadRooms();

      final user = ref.read(authProvider).user;

      if (user != null) {
        _webSocketService.connect(
          userId: user.id,
          onEvent: (event) {
            if (!mounted) return;

            switch (event['type']) {
              case 'rooms_changed':
                notifier.loadRooms(showLoading: false);
                break;
              case 'typing':
                ref.read(typingStatusProvider.notifier).handleEvent(event);
                break;
              case 'call_signal':
                if (event['action'] == 'ring' &&
                    '${event['to_user_id']}' == '${user.id}') {
                  final callId = event['call_id']?.toString() ?? '';

                  if (callId.isNotEmpty &&
                      DirectCallScreen.activeCallId == callId) {
                    break;
                  } else if (callId.isNotEmpty &&
                      DirectCallScreen.activeCallId != null) {
                    _webSocketService.sendCallSignal(
                      toUserId: int.tryParse('${event['from_user_id']}') ?? 0,
                      action: 'busy',
                      callId: callId,
                      media: event['media']?.toString() == 'video'
                          ? 'video'
                          : 'audio',
                    );
                  } else if (callId.isNotEmpty &&
                      _shownIncomingCallId != callId) {
                    _shownIncomingCallId = callId;

                    final callerId =
                        int.tryParse('${event['from_user_id']}') ?? 0;
                    String? callerAvatar = MediaUrl.resolve(
                      event['from_avatar']?.toString(),
                    );

                    if (callerAvatar == null && callerId > 0) {
                      for (final room in ref.read(roomsProvider).rooms) {
                        if (room.participant?.id == callerId &&
                            room.participant?.avatar?.trim().isNotEmpty ==
                                true) {
                          callerAvatar =
                              MediaUrl.resolve(room.participant!.avatar);
                          break;
                        }
                        for (final participant in room.participants) {
                          if (participant.id == callerId &&
                              participant.avatar?.trim().isNotEmpty ==
                                  true) {
                            callerAvatar =
                                MediaUrl.resolve(participant.avatar);
                            break;
                          }
                        }
                        if (callerAvatar != null) break;
                      }
                    }

                    Navigator.of(context, rootNavigator: true).push(
                      MaterialPageRoute(
                        fullscreenDialog: true,
                        builder: (_) => DirectCallScreen(
                          currentUserId: user.id,
                          peerId:
                          int.tryParse('${event['from_user_id']}') ??
                              0,
                          peerName:
                          event['from_nick']?.toString() ??
                              'Пользователь',
                          peerAvatar: callerAvatar,
                          callId: callId,
                          media: event['media']?.toString() == 'video'
                              ? 'video'
                              : 'audio',
                          incoming: true,
                        ),
                      ),
                    ).whenComplete(() {
                      if (_shownIncomingCallId == callId) {
                        _shownIncomingCallId = null;
                      }
                    });
                  }
                }
                break;
            }
          },
          onConnectionLost: () {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: AppTheme.error,
                duration: const Duration(seconds: 15),
                content: Row(
                  children: [
                    const Icon(Icons.wifi_off_rounded, color: Colors.white),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(AppStrings.t('connection_lost')),
                    ),
                  ],
                ),
              ),
            );
          },
          onConnectionRestored: () {
            if (!context.mounted) return;

            ScaffoldMessenger.of(context).hideCurrentSnackBar();

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                backgroundColor: Colors.green,
                duration: Duration(seconds: 3),
                content: Row(
                  children: [
                    Icon(Icons.wifi_rounded, color: Colors.white),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text('Соединение с BearCord восстановлено'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      }

      UpdateService.checkForUpdate(context);
    });
  }

  @override
  void dispose() {
    _webSocketService.disconnect();

    _roomCodeController.dispose();
    _dmTargetController.dispose();
    _searchController.dispose();

    super.dispose();
  }

  bool _isWide(BuildContext context) =>
      MediaQuery.of(context).size.width >= 900;

  void _openRoom(String code) {
    if (_isWide(context)) {
      setState(() => _activeRoomCode = code);
    } else {
      Navigator.pushNamed(context, '/chat', arguments: code);
    }
  }

  // ============================================================
  // PROFILE
  // ============================================================

  void _showProfileMenu() {
    AppHaptics.light();
    final user = ref.read(authProvider).user;

    if (user == null) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      isScrollControlled: true,
      builder: (sheetContext) {
        return _GlassBottomSheet(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 24),

                  CircleAvatar(
                    radius: 38,
                    backgroundColor: AppTheme.surfaceLight,
                    backgroundImage: user.avatar != null
                        ? NetworkImage(user.displayAvatar)
                        : null,
                    onBackgroundImageError: (_, __) {},
                    child: user.avatar == null
                        ? Text(
                      user.displayName.isNotEmpty
                          ? user.displayName[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        color: AppTheme.primary,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                        : null,
                  ),

                  const SizedBox(height: 12),

                  Text(
                    user.displayName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    '@${user.login}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 14,
                    ),
                  ),

                  const SizedBox(height: 22),

                  _GlassContainer(
                    borderRadius: 18,
                    padding: EdgeInsets.zero,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _GlassMenuButton(
                          icon: Icons.person_outline_rounded,
                          title: AppStrings.t('edit_profile'),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EditProfileScreen(),
                              ),
                            );
                          },
                        ),

                        Divider(
                          height: 1,
                          indent: 64,
                          color: AppTheme.divider,
                        ),

                        _GlassMenuButton(
                          icon: Icons.settings_rounded,
                          title: AppStrings.t('settings'),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SettingsScreen(),
                              ),
                            );
                          },
                        ),

                        Divider(
                          height: 1,
                          indent: 64,
                          color: AppTheme.divider,
                        ),

                        _GlassMenuButton(
                          icon: Icons.logout_rounded,
                          title: AppStrings.t('logout'),
                          color: AppTheme.error,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _showLogoutDialog();
                          },
                        ),

                        Divider(
                          height: 1,
                          indent: 64,
                          color: AppTheme.divider,
                        ),

                        _GlassMenuButton(
                          icon: Icons.close_rounded,
                          title: AppStrings.t('cancel'),
                          color: AppTheme.textSecondary,
                          onTap: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  void _showLogoutDialog() {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (dialogContext) {
        return _GlassDialog(
          icon: Icons.logout_rounded,
          iconColor: AppTheme.error,
          title: AppStrings.t('logout_confirm'),
          message: AppStrings.t('logout_message'),
          actions: [
            Expanded(
              child: _DialogButton(
                title: AppStrings.t('cancel'),
                onTap: () => Navigator.pop(dialogContext),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DialogButton(
                title: AppStrings.t('logout'),
                color: AppTheme.error,
                filled: true,
                onTap: () async {
                  Navigator.pop(dialogContext);

                  await ref.read(authProvider.notifier).logout();

                  if (!mounted) return;

                  Navigator.pushReplacementNamed(context, '/login');
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // CREATE / JOIN / DM
  // ============================================================

  void _showCreateRoomDialog() {
    _roomCodeController.clear();

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (dialogContext) {
        return _GlassDialog(
          icon: Icons.add_circle_outline_rounded,
          title: AppStrings.t('create_room'),
          message:
          'Можно указать собственный код или оставить поле пустым.',
          content: _GlassTextField(
            controller: _roomCodeController,
            label: 'Код комнаты',
            hint: 'например: myroom',
            icon: Icons.tag_rounded,
          ),
          actions: [
            Expanded(
              child: _DialogButton(
                title: AppStrings.t('cancel'),
                onTap: () => Navigator.pop(dialogContext),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DialogButton(
                title: AppStrings.t('create'),
                color: AppTheme.primary,
                filled: true,
                onTap: () async {
                  final code = _roomCodeController.text.trim();

                  final roomCode = code.isEmpty
                      ? DateTime.now()
                      .millisecondsSinceEpoch
                      .toString()
                      .substring(6)
                      : code;

                  await ref
                      .read(roomsProvider.notifier)
                      .createRoom(roomCode);

                  _roomCodeController.clear();

                  if (!mounted) return;

                  Navigator.pop(dialogContext);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  void _showJoinRoomDialog() {
    _roomCodeController.clear();

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (dialogContext) {
        return _GlassDialog(
          icon: Icons.login_rounded,
          title: AppStrings.t('join_room'),
          message: 'Введите код комнаты, чтобы присоединиться.',
          content: _GlassTextField(
            controller: _roomCodeController,
            label: 'Код комнаты',
            hint: 'например: myroom',
            icon: Icons.tag_rounded,
          ),
          actions: [
            Expanded(
              child: _DialogButton(
                title: AppStrings.t('cancel'),
                onTap: () => Navigator.pop(dialogContext),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DialogButton(
                title: AppStrings.t('join'),
                color: AppTheme.primary,
                filled: true,
                onTap: () async {
                  final code = _roomCodeController.text.trim();

                  if (code.isEmpty) return;

                  await ref.read(roomsProvider.notifier).joinRoom(code);

                  _roomCodeController.clear();

                  if (!mounted) return;

                  Navigator.pop(dialogContext);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  void _showCreateDMDialog() {
    _dmTargetController.clear();

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (dialogContext) {
        return _GlassDialog(
          icon: Icons.chat_bubble_outline_rounded,
          title: AppStrings.t('new_message'),
          message:
          'Введите логин пользователя, которому хотите написать.',
          content: _GlassTextField(
            controller: _dmTargetController,
            label: 'Логин пользователя',
            hint: 'например: john',
            icon: Icons.person_outline_rounded,
          ),
          actions: [
            Expanded(
              child: _DialogButton(
                title: AppStrings.t('cancel'),
                onTap: () => Navigator.pop(dialogContext),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _DialogButton(
                title: AppStrings.t('write'),
                color: AppTheme.primary,
                filled: true,
                onTap: () async {
                  final target = _dmTargetController.text.trim();

                  if (target.isEmpty) return;

                  try {
                    final userId = await ref
                        .read(roomsProvider.notifier)
                        .getUserIdByLogin(target);

                    if (userId == null) {
                      if (!mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Пользователь "$target" не найден',
                          ),
                          backgroundColor: AppTheme.error,
                        ),
                      );
                      return;
                    }

                    final roomCode = await ref
                        .read(roomsProvider.notifier)
                        .createDMRoom(userId);

                    if (roomCode == null) {
                      if (!mounted) return;

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Не удалось создать личный чат',
                          ),
                          backgroundColor: AppTheme.error,
                        ),
                      );
                      return;
                    }

                    _dmTargetController.clear();

                    if (!mounted) return;

                    Navigator.pop(dialogContext);

                    _openRoom(roomCode);
                  } catch (e) {
                    if (!mounted) return;

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Ошибка: $e'),
                        backgroundColor: AppTheme.error,
                      ),
                    );
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // BUILD (адаптив)
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final roomsState = ref.watch(roomsProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;

        if (!isWide) {
          return _buildPhoneScaffold(authState, roomsState);
        }

        final sidebarWidth =
        constraints.maxWidth < 1200 ? 340.0 : 380.0;

        return Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: Row(
            children: [
              SizedBox(
                width: sidebarWidth,
                child: _buildSidebar(authState, roomsState),
              ),
              Container(
                width: 0.7,
                color: AppTheme.glassBorderStrong,
              ),
              Expanded(child: _buildRightPane()),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // PHONE SCAFFOLD
  // ============================================================

  Widget _buildPhoneScaffold(
      AuthState authState,
      RoomsState roomsState,
      ) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      extendBody: true,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(authState),
      body: Stack(
        children: [
          _AmbientBackground(),
          SafeArea(
            bottom: false,
            child: roomsState.isLoading
                ? Center(child: _LoadingIndicator())
                : roomsState.error != null
                ? _buildErrorState(roomsState.error!)
                : roomsState.rooms.isEmpty
                ? _buildEmptyState()
                : _buildRoomsList(roomsState),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(
        showButtons: roomsState.rooms.isNotEmpty,
      ),
    );
  }

  // ============================================================
  // SIDEBAR (широкий экран)
  // ============================================================

  Widget _buildSidebar(
      AuthState authState,
      RoomsState roomsState,
      ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: _buildSidebarHeader(authState),
          ),
          Expanded(
            child: Stack(
              children: [
                _AmbientBackground(),
                SafeArea(
                  top: false,
                  bottom: false,
                  child: roomsState.isLoading
                      ? Center(child: _LoadingIndicator())
                      : roomsState.error != null
                      ? _buildErrorState(roomsState.error!)
                      : roomsState.rooms.isEmpty
                      ? _buildEmptyState()
                      : _buildRoomsList(roomsState),
                ),
              ],
            ),
          ),
          _buildBottomBar(
            showButtons: roomsState.rooms.isNotEmpty,
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarHeader(AuthState authState) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: AppTheme.primary,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.65),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Text(
            'BearCord',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
            ),
          ),
          const Spacer(),
          if (authState.user != null)
            GestureDetector(
              onTap: _showProfileMenu,
              child: _GlassAvatar(user: authState.user!),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // RIGHT PANE (широкий экран)
  // ============================================================

  Widget _buildRightPane() {
    if (_activeRoomCode == null) {
      return _buildWelcomePlaceholder();
    }

    return ChatScreen(
      key: ValueKey(_activeRoomCode),
      code: _activeRoomCode!,
    );
  }

  Widget _buildWelcomePlaceholder() {
    return Stack(
      fit: StackFit.expand,
      children: [
        _AmbientBackground(),
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Icon(
                    Icons.pets_rounded,
                    color: AppTheme.primary,
                    size: 48,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Добро пожаловать в BearCord',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Выберите чат слева или создайте новую комнату,\nчтобы начать общение.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: const [
                  _KeyHint(label: 'Ctrl/⌘ + K', text: 'поиск'),
                  _KeyHint(label: 'Enter', text: 'отправить'),
                  _KeyHint(label: 'Shift + Enter', text: 'новая строка'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // APP BAR (phone)
  // ============================================================

  PreferredSizeWidget _buildAppBar(AuthState authState) {
    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      toolbarHeight: 64,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppTheme.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primary.withValues(alpha: 0.65),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 9),
              Text(
                'BearCord',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.7,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            AppStrings.t('your_chats'),
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      actions: [
        if (authState.user != null)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GestureDetector(
              onTap: _showProfileMenu,
              child: _GlassAvatar(user: authState.user!),
            ),
          ),
      ],
    );
  }

  // ============================================================
  // ROOMS LIST
  // ============================================================

  Widget _buildRoomsList(RoomsState roomsState) {
    final List<Room> allRooms = roomsState.rooms;

    final filteredRooms = allRooms.where((room) {
      final isBot = room.isBotRoom || room.participant?.isBot == true;

      if (_roomFilter == 'bots' && !isBot) return false;
      if (_roomFilter == 'saved' && !room.isSaved) return false;
      if (_roomFilter == 'groups' && !room.isGroup) return false;
      if (_roomFilter == 'personal' && (!room.isDm || isBot)) return false;

      if (_searchQuery.isEmpty) return true;

      return room.displayName.toLowerCase().contains(_searchQuery) ||
          room.code.toLowerCase().contains(_searchQuery) ||
          (room.participant?.login.toLowerCase().contains(_searchQuery) ??
              false);
    }).toList(growable: false);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
          child: Container(
            height: 46,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.glassBorder),
            ),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 15,
              ),
              decoration: InputDecoration(
                hintText: AppStrings.t('search_chats'),
                prefixIcon: const Icon(Icons.search_rounded, size: 21),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                  tooltip: AppStrings.t('clear_search'),
                  onPressed: _searchController.clear,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ),
        if (_roomFilter == 'all' && _searchQuery.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Material(
              color: AppTheme.primary.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () async {
                  AppHaptics.selection();

                  final saved = allRooms
                      .where((room) => room.isSaved)
                      .toList(growable: false);
                  final existing = saved.isEmpty ? null : saved.first;

                  if (existing != null) {
                    if (!mounted) return;
                    _openRoom(existing.code);
                    return;
                  }

                  try {
                    final api = ApiClient();
                    late final String code;
                    try {
                      code = await api.createSavedRoom();
                    } finally {
                      api.dispose();
                    }
                    await ref
                        .read(roomsProvider.notifier)
                        .loadRooms(showLoading: false);

                    if (mounted) _openRoom(code);
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Не удалось открыть Сохранённое: $e',
                          ),
                        ),
                      );
                    }
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.bookmark_rounded,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.t('saved'),
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppStrings.t('saved_note'),
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppTheme.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _roomFilterChip(label: AppStrings.t('all'), value: 'all'),
                const SizedBox(width: 8),
                _roomFilterChip(
                  label: AppStrings.t('personal'),
                  value: 'personal',
                ),
                const SizedBox(width: 8),
                _roomFilterChip(
                  label: AppStrings.t('groups'),
                  value: 'groups',
                ),
                const SizedBox(width: 8),
                _roomFilterChip(label: AppStrings.t('bots'), value: 'bots'),
                const SizedBox(width: 8),
                _roomFilterChip(label: AppStrings.t('saved'), value: 'saved'),
              ],
            ),
          ),
        ),
        if (_searchQuery.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Text(
                  _roomFilter == 'bots'
                      ? AppStrings.t('bots')
                      : _roomFilter == 'saved'
                      ? AppStrings.t('saved')
                      : _roomFilter == 'groups'
                      ? AppStrings.t('groups')
                      : _roomFilter == 'personal'
                      ? AppStrings.t('personal')
                      : AppStrings.t('all_chats'),
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '${filteredRooms.length}',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: filteredRooms.isEmpty
              ? Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _searchQuery.isEmpty
                        ? Icons.forum_outlined
                        : Icons.search_off_rounded,
                    size: 42,
                    color: AppTheme.textMuted,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _searchQuery.isEmpty
                        ? AppStrings.t('no_chats')
                        : AppStrings.t('not_found'),
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          )
              : ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 120),
            itemCount: filteredRooms.length,
            separatorBuilder: (_, __) => Padding(
              padding: const EdgeInsets.only(left: 84),
              child: Container(
                height: 0.6,
                color: AppTheme.divider,
              ),
            ),
            itemBuilder: (context, index) {
              final room = filteredRooms[index];

              return RoomItem(
                key: ValueKey(room.code),
                room: room,
                onTap: () => _openRoom(room.code),
                onAction: (action) async {
                  if (action == 'open') {
                    _openRoom(room.code);
                  } else if (action == 'bot_manage') {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BotsScreen(),
                      ),
                    );
                    if (mounted) {
                      await ref
                          .read(roomsProvider.notifier)
                          .loadRooms(showLoading: false);
                    }
                  } else if (action == 'hide' || action == 'leave') {
                    try {
                      final api = ApiClient();
                      try {
                        if (action == 'leave') {
                          await api.leaveRoom(room.code);
                        } else {
                          await api.deleteRoom(room.code);
                        }
                      } finally {
                        api.dispose();
                      }
                      await ref
                          .read(roomsProvider.notifier)
                          .loadRooms(showLoading: false);
                      AppHaptics.success();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(
                          SnackBar(
                            content: Text(
                              'Не удалось выполнить действие: $e',
                            ),
                          ),
                        );
                      }
                    }
                  }
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // ============================================================
  // EMPTY / ERROR / CHIPS
  // ============================================================

  Widget _buildEmptyState() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 380;

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            compact ? 20 : 28,
            112,
            compact ? 20 : 28,
            130,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - 160,
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _HeroIcon(
                    icon: Icons.forum_rounded,
                    size: compact ? 78 : 94,
                  ),
                  SizedBox(height: compact ? 18 : 24),
                  Text(
                    'Готовы к новому чату?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Создай пространство для друзей\n'
                        'или начни личный диалог.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 28),
                  _buildResponsiveActions(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _GlassIcon(
              icon: Icons.cloud_off_rounded,
              size: 78,
              color: AppTheme.error,
            ),
            const SizedBox(height: 20),
            Text(
              'Не удалось загрузить чаты',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            _DialogButton(
              title: AppStrings.t('retry'),
              color: AppTheme.primary,
              filled: true,
              onTap: () => ref.read(roomsProvider.notifier).loadRooms(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roomFilterChip({
    required String label,
    required String value,
  }) {
    final active = _roomFilter == value;

    return Material(
      color: active
          ? Theme.of(context).colorScheme.primary
          : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () {
          AppHaptics.selection();
          setState(() => _roomFilter = value);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 9,
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: .72),
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // BOTTOM BAR
  // ============================================================

  Widget _buildBottomBar({required bool showButtons}) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: _GlassContainer(
          borderRadius: 28,
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          child: Row(
            children: [
              Expanded(
                child: _BottomAction(
                  icon: Icons.add_rounded,
                  label: 'Создать',
                  onTap: _showCreateRoomDialog,
                ),
              ),
              Expanded(
                child: _BottomAction(
                  icon: Icons.login_rounded,
                  label: 'Войти',
                  onTap: _showJoinRoomDialog,
                ),
              ),
              Expanded(
                child: _BottomAction(
                  icon: Icons.chat_bubble_rounded,
                  label: 'ЛС',
                  onTap: _showCreateDMDialog,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // RESPONSIVE ACTIONS
  // ============================================================

  Widget _buildResponsiveActions() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 330) {
          return Column(
            children: [
              _LargeAction(
                icon: Icons.add_rounded,
                title: AppStrings.t('create_room'),
                onTap: _showCreateRoomDialog,
              ),
              const SizedBox(height: 10),
              _LargeAction(
                icon: Icons.login_rounded,
                title: AppStrings.t('join_room'),
                onTap: _showJoinRoomDialog,
              ),
              const SizedBox(height: 10),
              _LargeAction(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'Написать сообщение',
                onTap: _showCreateDMDialog,
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              child: _LargeAction(
                icon: Icons.add_rounded,
                title: AppStrings.t('create'),
                onTap: _showCreateRoomDialog,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _LargeAction(
                icon: Icons.login_rounded,
                title: AppStrings.t('join'),
                onTap: _showJoinRoomDialog,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _LargeAction(
                icon: Icons.chat_bubble_outline_rounded,
                title: AppStrings.t('direct_message'),
                onTap: _showCreateDMDialog,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ============================================================
// KEY HINT
// ============================================================

class _KeyHint extends StatelessWidget {
  final String label;
  final String text;

  const _KeyHint({required this.label, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// BACKGROUND / ORBS
// ============================================================

class _AmbientBackground extends StatelessWidget {
  _AmbientBackground();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -120,
            right: -100,
            child: _GlowOrb(
              size: 320,
              color: AppTheme.primary.withValues(alpha: 0.11),
            ),
          ),
          Positioned(
            top: 260,
            left: -180,
            child: _GlowOrb(
              size: 300,
              color: AppTheme.primary.withValues(alpha: 0.045),
            ),
          ),
          Positioned(
            bottom: -170,
            right: -100,
            child: _GlowOrb(
              size: 320,
              color: Colors.white.withValues(alpha: 0.018),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  final double size;
  final Color color;

  _GlowOrb({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 65, sigmaY: 65),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
        ),
      ),
    );
  }
}

class _LoadingIndicator extends StatelessWidget {
  _LoadingIndicator();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 62,
      height: 62,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        shape: BoxShape.circle,
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.20),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(19),
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          color: AppTheme.primary,
        ),
      ),
    );
  }
}

class _HeroIcon extends StatelessWidget {
  final IconData icon;
  final double size;

  _HeroIcon({required this.icon, this.size = 90});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            AppTheme.primary.withValues(alpha: 0.22),
            AppTheme.primary.withValues(alpha: 0.035),
          ],
        ),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.20),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.14),
            blurRadius: 45,
            spreadRadius: 4,
          ),
        ],
      ),
      child: Icon(
        icon,
        color: AppTheme.primary,
        size: size * 0.40,
      ),
    );
  }
}

// ============================================================
// GLASS CONTAINER
// ============================================================

class _GlassContainer extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  _GlassContainer({
    required this.child,
    this.borderRadius = 20,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: AppTheme.glass,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: AppTheme.glassBorderStrong),
            boxShadow: AppTheme.isLight
                ? const [
              BoxShadow(
                color: Color(0x10000000),
                blurRadius: 16,
                offset: Offset(0, 5),
              )
            ]
                : [
              BoxShadow(
                color: Colors.black.withValues(alpha: .18),
                blurRadius: 25,
                offset: const Offset(0, 10),
              )
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

// ============================================================
// AVATAR / ICON / ACTIONS / HEADERS / MENUS / DIALOGS
// ============================================================

class _GlassAvatar extends StatelessWidget {
  final dynamic user;

  _GlassAvatar({required this.user});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.glassLight,
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: CircleAvatar(
        backgroundColor: AppTheme.surfaceLight,
        backgroundImage: user.avatar != null
            ? NetworkImage(user.displayAvatar)
            : null,
        child: user.avatar == null
            ? Text(
          user.displayName.isNotEmpty
              ? user.displayName[0].toUpperCase()
              : '?',
          style: TextStyle(
            color: AppTheme.primary,
            fontWeight: FontWeight.w700,
          ),
        )
            : null,
      ),
    );
  }
}

class _GlassIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color color;

  _GlassIcon({
    required this.icon,
    this.size = 80,
    Color? color,
  }) : color = color ?? AppTheme.primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.10),
        border: Border.all(
          color: color.withValues(alpha: 0.20),
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.10),
            blurRadius: 30,
          ),
        ],
      ),
      child: Icon(
        icon,
        color: color,
        size: size * 0.46,
      ),
    );
  }
}

class _BottomAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  _BottomAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(20),
        splashColor: AppTheme.primary.withValues(alpha: 0.12),
        highlightColor: AppTheme.primary.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: AppTheme.primary,
                  size: 19,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LargeAction extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  _LargeAction({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _GlassContainer(
      borderRadius: 20,
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          splashColor: AppTheme.primary.withValues(alpha: 0.10),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 15,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    icon,
                    color: AppTheme.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassMenuButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  _GlassMenuButton({
    required this.icon,
    required this.title,
    required this.onTap,
    Color? color,
  }) : color = color ?? AppTheme.primary;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minVerticalPadding: 8,
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 21),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _GlassTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;

  _GlassTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autocorrect: false,
      style: TextStyle(color: AppTheme.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: AppTheme.primary),
      ),
    );
  }
}

class _GlassDialog extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String message;
  final Widget? content;
  final List<Widget> actions;

  _GlassDialog({
    required this.icon,
    Color? iconColor,
    required this.title,
    required this.message,
    this.content,
    required this.actions,
  }) : iconColor = iconColor ?? AppTheme.primary;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 24,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.isLight
                  ? Colors.white.withValues(alpha: .94)
                  : AppTheme.surface.withValues(alpha: .88),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppTheme.glassBorderStrong),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: iconColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icon, color: iconColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  if (content != null) ...[
                    const SizedBox(height: 18),
                    content!,
                  ],
                  const SizedBox(height: 20),
                  Row(children: actions),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  final String title;
  final Color color;
  final bool filled;
  final VoidCallback onTap;

  _DialogButton({
    required this.title,
    required this.onTap,
    Color? color,
    this.filled = false,
  }) : color = color ?? AppTheme.textSecondary;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: Material(
        color: filled ? color : AppTheme.glassLight,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: () {
            AppHaptics.light();
            onTap();
          },
          borderRadius: BorderRadius.circular(15),
          child: Center(
            child: Text(
              title,
              style: TextStyle(
                color: filled ? Colors.black : color,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// GLASS BOTTOM SHEET (прозрачный)
// ============================================================

class _GlassBottomSheet extends StatelessWidget {
  final Widget child;

  _GlassBottomSheet({required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(30),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(30),
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}