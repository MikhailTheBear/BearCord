// lib/features/chat/widgets/message_bubble.dart

import 'dart:typed_data';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../config/app_localizations.dart';
import '../../../config/app_theme.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/message.dart';
import '../../../core/services/app_haptics.dart';
import '../../../core/services/message_translation_service.dart';
import '../../../shared/widgets/user_avatar.dart';
import 'media/audio_message_player.dart';
import 'media/video_message_player.dart';
import 'message_rich_text.dart';

class MessageBubble extends StatefulWidget {
  final Message message;
  final Message? repliedMessage;
  final bool isMy;
  final bool showReadStatus;
  final bool isRead;
  final Function(String) onEdit;
  final VoidCallback onDelete;
  final Function(String) onReaction;
  final VoidCallback? onReply;
  final VoidCallback? onForward;

  MessageBubble({
    super.key,
    required this.message,
    this.repliedMessage,
    required this.isMy,
    this.showReadStatus = true,
    this.isRead = false,
    required this.onEdit,
    required this.onDelete,
    required this.onReaction,
    this.onReply,
    this.onForward,
  });

  @override
  State<MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<MessageBubble> {
  Offset? _menuPosition;
  OverlayEntry? _menuOverlay;

  Message get message => widget.message;
  Message? get repliedMessage => widget.repliedMessage;
  bool get isMy => widget.isMy;
  bool get showReadStatus => widget.showReadStatus;
  bool get isRead => widget.isRead;
  Function(String) get onEdit => widget.onEdit;
  VoidCallback get onDelete => widget.onDelete;
  Function(String) get onReaction => widget.onReaction;
  VoidCallback? get onReply => widget.onReply;
  VoidCallback? get onForward => widget.onForward;

  static const List<String> _availableReactions = [
    '👍', '❤️', '😂', '😮', '😢', '😡', '🔥', '💀', '🥰', '👏',
    '🎉', '🤔', '🙌', '💯', '👀', '🚀', '🐻', '✨', '🙏', '☠️',
    '😎', '😭', '🤣', '💔', '❤️‍🔥', '🤝', '🫡', '🥳', '🤩', '💖',
  ];

  static const String _fileBaseUrl = 'https://hub.tailsbear.ru';

  @override
  void dispose() {
    _menuOverlay?.remove();
    _menuOverlay = null;
    super.dispose();
  }

  void _closeMenu() {
    _menuOverlay?.remove();
    _menuOverlay = null;
  }

  // ============================================================
  // REACTION PICKER (прозрачный + блюр)
  // ============================================================

  Future<String?> _pickReaction(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (sheetContext) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius:
              const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        AppStrings.t('choose_reaction'),
                        style: Theme.of(sheetContext).textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Flexible(
                      child: GridView.builder(
                        shrinkWrap: true,
                        itemCount: _availableReactions.length,
                        gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 5,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                        itemBuilder: (_, index) => InkWell(
                          borderRadius: BorderRadius.circular(15),
                          splashColor:
                          AppTheme.primary.withValues(alpha: .12),
                          highlightColor:
                          AppTheme.primary.withValues(alpha: .06),
                          onTap: () => Navigator.pop(
                            sheetContext,
                            _availableReactions[index],
                          ),
                          child: Center(
                            child: Text(
                              _availableReactions[index],
                              style: const TextStyle(fontSize: 29),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // URL / FILE HELPERS
  // ============================================================

  String _resolveUrl(String url) {
    final value = url.trim();
    if (value.isEmpty) return '';
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('/')) return '$_fileBaseUrl$value';
    return '$_fileBaseUrl/$value';
  }

  String _fileExtension(String value) {
    final clean = value
        .split('?')
        .first
        .split('#')
        .first
        .toLowerCase();
    final dot = clean.lastIndexOf('.');
    if (dot == -1 || dot == clean.length - 1) return '';
    return clean.substring(dot + 1);
  }

  bool _isImageExtension(String value) {
    const extensions = {
      'jpg',
      'jpeg',
      'png',
      'webp',
      'bmp',
      'gif',
      'avif',
      'heic',
      'heif',
    };
    return extensions.contains(_fileExtension(value));
  }

  bool _isGifExtension(String value) {
    return _fileExtension(value) == 'gif';
  }

  bool _looksLikeImage() {
    final fileUrl = message.fileUrl?.trim() ?? '';
    final fileName = message.fileName?.trim() ?? '';
    final content = message.content.trim();
    return message.isAnyImage ||
        _isImageExtension(fileUrl) ||
        _isImageExtension(fileName) ||
        _isImageExtension(content);
  }

  bool _looksLikeGif() {
    final fileUrl = message.fileUrl?.trim() ?? '';
    final fileName = message.fileName?.trim() ?? '';
    final content = message.content.trim();
    return message.isGif ||
        _isGifExtension(fileUrl) ||
        _isGifExtension(fileName) ||
        _isGifExtension(content);
  }

  // ============================================================
  // CONTEXT MENU (в точке тапа + анимация + блюр)
  // ============================================================

  void _showContextMenu(Offset globalPosition) {
    if (_menuOverlay != null) {
      _closeMenu();
      return;
    }

    AppHaptics.medium();
    _menuPosition = globalPosition;

    final overlay = Overlay.of(context);
    _menuOverlay = OverlayEntry(
      builder: (overlayContext) {
        final media = MediaQuery.of(overlayContext);
        final screen = media.size;
        final safeTop = media.padding.top;
        final safeBottom = media.padding.bottom;

        const menuWidth = 220.0;
        const menuHeight = 340.0;
        const gap = 8.0;

        final tap = _menuPosition ??
            Offset(screen.width / 2, screen.height / 2);

        double left = tap.dx + gap;
        double top = tap.dy + gap;

        if (left + menuWidth > screen.width - 8) {
          left = screen.width - menuWidth - 8;
        }
        if (left < 8) left = 8;

        if (top + menuHeight > screen.height - safeBottom - 8) {
          top = tap.dy - menuHeight - gap;
        }
        if (top < safeTop + 8) top = safeTop + 8;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeMenu,
              ),
            ),
            Positioned(
              left: left,
              top: top,
              child: Material(
                color: Colors.transparent,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 170),
                  curve: Curves.easeOutBack,
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.88 + 0.12 * value,
                        alignment: Alignment.topLeft,
                        child: child,
                      ),
                    );
                  },
                  child: _GlassContextMenu(
                    message: message,
                    isMy: isMy,
                    onReply: onReply,
                    onForward: onForward,
                    onAction: (action) {
                      _closeMenu();
                      _handleAction(action, overlayContext);
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_menuOverlay!);
  }

  Future<void> _handleAction(String action, BuildContext ctx) async {
    AppHaptics.selection();

    if (action == 'add_reaction') {
      final reaction = await _pickReaction(ctx);
      if (reaction != null) onReaction(reaction);
      return;
    }

    switch (action) {
      case 'download':
        _downloadFile(ctx);
        break;
      case 'reply':
        onReply?.call();
        break;
      case 'forward':
        onForward?.call();
        break;
      case 'copy':
        _copyText(ctx);
        break;
      case 'translate':
        await _translateMessage(ctx);
        break;
      case 'edit':
        _showEditDialog(ctx);
        break;
      case 'delete':
        _showDeleteDialog(ctx);
        break;
    }
  }

  // ============================================================
  // TRANSLATE
  // ============================================================

  Future<void> _translateMessage(BuildContext context) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 14),
            Expanded(child: Text('Переводим сообщение…')),
          ],
        ),
      ),
    );

    try {
      final language = AppStrings.languageNotifier.value;
      final translated = await MessageTranslationService.instance.translate(
        message.content,
        targetLanguage: language,
      );
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Перевод'),
          content: SingleChildScrollView(child: SelectableText(translated)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось перевести: $error')),
      );
    }
  }

  // ============================================================
  // COPY
  // ============================================================

  void _copyText(BuildContext context) {
    if (message.content.isEmpty) return;
    Clipboard.setData(ClipboardData(text: message.content));

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Text(AppStrings.t('copy_done')),
            ],
          ),
          backgroundColor: AppTheme.success,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          duration: const Duration(seconds: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  // ============================================================
  // EDIT DIALOG
  // ============================================================

  void _showEditDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      builder: (dialogContext) {
        return _EditMessageDialog(
          initialText: message.content,
          onSave: onEdit,
        );
      },
    );
  }

  // ============================================================
  // DELETE DIALOG
  // ============================================================

  void _showDeleteDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.60),
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: AppTheme.error.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    color: AppTheme.error,
                    size: 29,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Удалить сообщение?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Сообщение будет удалено для всех участников чата.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: Text(
                          'Отмена',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          onDelete();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.error,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: const Text(
                          'Удалить',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: isMy ? 54 : 10,
        right: isMy ? 10 : 54,
        top: 4,
        bottom: 4,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment:
        isMy ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isMy)
            Padding(
              padding: const EdgeInsets.only(right: 9, bottom: 3),
              child: UserAvatar(
                avatarUrl: message.displayAvatar,
                name: message.nick,
                size: 36,
                showOnlineIndicator: false,
              ),
            ),
          Flexible(
            child: GestureDetector(
              onLongPressStart: (details) =>
                  _showContextMenu(details.globalPosition),
              onSecondaryTapDown: (details) =>
                  _showContextMenu(details.globalPosition),
              child: _buildBubble(context),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUBBLE
  // ============================================================

  Widget _buildBubble(BuildContext context) {
    final bubbleColor = isMy
        ? AppTheme.primary.withValues(alpha: 0.15)
        : AppTheme.surfaceLight;

    final borderColor = isMy
        ? AppTheme.primary.withValues(alpha: 0.18)
        : AppTheme.divider.withValues(alpha: 0.75);

    return Container(
      constraints: const BoxConstraints(maxWidth: 540),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 9),
      decoration: BoxDecoration(
        color: bubbleColor,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isMy ? 18 : 5),
          bottomRight: Radius.circular(isMy ? 5 : 18),
        ),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.repliedTo != null) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.075),
                borderRadius: BorderRadius.circular(9),
                border: Border(
                  left: BorderSide(color: AppTheme.primary, width: 3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    repliedMessage?.nick ?? 'Ответ на сообщение',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    repliedMessage?.content.isNotEmpty == true
                        ? repliedMessage!.content
                        : (repliedMessage?.fileName ?? 'Сообщение'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!isMy) ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    message.nick,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
          ],
          _buildContent(context),
          const SizedBox(height: 5),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatTime(message.createdAt),
                style: TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (message.isEdited) ...[
                const SizedBox(width: 5),
                Icon(
                  Icons.edit_rounded,
                  color: AppTheme.textMuted,
                  size: 10,
                ),
                const SizedBox(width: 2),
                Text(
                  'изменено',
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 9,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              if (isMy && showReadStatus) ...[
                const SizedBox(width: 5),
                Icon(
                  isRead ? Icons.done_all_rounded : Icons.check_rounded,
                  color: isRead ? AppTheme.primary : AppTheme.textMuted,
                  size: 13,
                ),
              ],
            ],
          ),
          if (message.reactions.isNotEmpty) ...[
            const SizedBox(height: 6),
            _buildReactions(),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // CONTENT
  // ============================================================

  Widget _buildContent(BuildContext context) {
    if (message.isDeleted) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.delete_outline_rounded,
            color: AppTheme.textMuted,
            size: 16,
          ),
          const SizedBox(width: 7),
          Text(
            'Сообщение удалено',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 14,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      );
    }

    if (_looksLikeGif()) return _buildGifContent(context);
    if (_looksLikeImage()) return _buildImageContent(context);

    final rawUrl = message.fileUrl?.trim().isNotEmpty == true
        ? message.fileUrl!.trim()
        : message.content.trim();

    final extension = _fileExtension(
      message.fileName?.trim().isNotEmpty == true
          ? message.fileName!
          : rawUrl,
    );

    const audioExtensions = {
      'mp3',
      'wav',
      'ogg',
      'm4a',
      'aac',
      'flac',
      'opus',
    };

    const videoExtensions = {
      'mp4',
      'mov',
      'm4v',
      'webm',
      'mkv',
      'avi',
    };

    if (message.isAudio || audioExtensions.contains(extension)) {
      return AudioMessagePlayer(
        key: ValueKey('audio_${message.id}'),
        url: _resolveUrl(rawUrl),
        fileName: message.fileName ?? 'Аудио',
      );
    }

    if (message.isVideo || videoExtensions.contains(extension)) {
      return VideoMessagePlayer(
        key: ValueKey('video_${message.id}'),
        url: _resolveUrl(rawUrl),
        fileName: message.fileName ?? 'Видео',
      );
    }

    if (message.isFile) return _buildFileContent(context);

    return MessageRichText(data: message.content);
  }

  // ============================================================
  // IMAGE
  // ============================================================

  Widget _buildImageContent(BuildContext context) {
    final rawUrl = message.fileUrl != null &&
        message.fileUrl!.trim().isNotEmpty
        ? message.fileUrl!.trim()
        : message.content.trim();

    final url = _resolveUrl(rawUrl);
    if (url.isEmpty) return _buildImageError();

    return GestureDetector(
      onTap: () => _openFullScreenImage(context, url),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Image.network(
              url,
              width: 300,
              height: 220,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return _buildImageLoading(loadingProgress);
              },
              errorBuilder: (context, error, stackTrace) {
                debugPrint('IMAGE LOAD ERROR: $error');
                debugPrint('IMAGE URL: $url');
                return _buildImageError();
              },
            ),
            _buildFullscreenButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildImageLoading(ImageChunkEvent loadingProgress) {
    return Container(
      width: 300,
      height: 220,
      color: AppTheme.surface,
      child: Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: AppTheme.primary,
          value: loadingProgress.expectedTotalBytes != null
              ? loadingProgress.cumulativeBytesLoaded /
              loadingProgress.expectedTotalBytes!
              : null,
        ),
      ),
    );
  }

  Widget _buildFullscreenButton() {
    return Positioned(
      right: 8,
      bottom: 8,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.fullscreen_rounded,
          color: Colors.white,
          size: 18,
        ),
      ),
    );
  }

  Widget _buildImageError() {
    return Container(
      width: 300,
      height: 220,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.broken_image_outlined,
              size: 42,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 8),
            Text(
              'Не удалось загрузить изображение',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // GIF
  // ============================================================

  Widget _buildGifContent(BuildContext context) {
    final rawUrl = message.fileUrl != null &&
        message.fileUrl!.trim().isNotEmpty
        ? message.fileUrl!.trim()
        : message.content.trim();

    final url = _resolveUrl(rawUrl);
    if (url.isEmpty) return _buildGifError();

    return GestureDetector(
      onTap: () => _openFullScreenImage(context, url),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Image.network(
              url,
              width: 300,
              height: 220,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Container(
                  width: 300,
                  height: 220,
                  color: AppTheme.surface,
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.primary,
                    ),
                  ),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                debugPrint('GIF LOAD ERROR: $error');
                debugPrint('GIF URL: $url');
                return _buildGifError();
              },
            ),
            Positioned(
              left: 10,
              bottom: 10,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'GIF',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            _buildFullscreenButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildGifError() {
    return Container(
      width: 300,
      height: 220,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.broken_image_outlined,
            color: AppTheme.textMuted,
            size: 36,
          ),
          const SizedBox(height: 7),
          Text(
            'Не удалось загрузить GIF',
            style: TextStyle(
              color: AppTheme.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FILE
  // ============================================================

  Future<void> _downloadFile(BuildContext context) async {
    final rawUrl = message.fileUrl?.trim().isNotEmpty == true
        ? message.fileUrl!.trim()
        : message.content.trim();
    if (rawUrl.isEmpty) {
      _showFileMessage(context, AppStrings.t('no_file_link'));
      return;
    }

    final url = _resolveUrl(rawUrl);
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) {
      _showFileMessage(context, AppStrings.t('open_file_error'));
      return;
    }

    var fileName = message.fileName?.trim() ?? '';
    if (fileName.isEmpty) {
      fileName = uri.pathSegments.isNotEmpty
          ? uri.pathSegments.last
          : 'BearCord-файл';
    }
    fileName = fileName.split('/').last.split('\\').last;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text('Скачивание $fileName…')),
            ],
          ),
          duration: const Duration(seconds: 30),
        ),
      );

    try {
      final token = await ApiClient().getToken();
      final response = await Dio().get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
          headers: {
            if (token != null && token.isNotEmpty)
              'Authorization': 'Bearer $token',
          },
        ),
      );

      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('Пустой файл');
      }

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Сохранить файл',
        fileName: fileName,
        bytes: Uint8List.fromList(bytes),
      );

      if (!context.mounted || savedPath == null) return;
      _showFileMessage(context, 'Файл сохранён');
    } catch (error) {
      debugPrint('FILE DOWNLOAD ERROR: $error');
      if (!context.mounted) return;
      _showFileMessage(context, 'Не удалось скачать файл');
    }
  }

  void _showFileMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Widget _buildFileContent(BuildContext context) {
    IconData icon = Icons.insert_drive_file_rounded;
    if (message.isVideo) {
      icon = Icons.movie_rounded;
    } else if (message.isAudio) {
      icon = Icons.music_note_rounded;
    }

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _downloadFile(context),
        child: Container(
          constraints: const BoxConstraints(
            minWidth: 240,
            maxWidth: 340,
          ),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.divider),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  color: AppTheme.primary,
                  size: 23,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message.fileName ?? 'Файл',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (message.fileSize != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _formatFileSize(message.fileSize!),
                        style: TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppTheme.surfaceLight,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_downward_rounded,
                  color: AppTheme.textSecondary,
                  size: 17,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // REACTIONS
  // ============================================================

  Widget _buildReactions() {
    final grouped = <String, List<String>>{};
    for (final reaction in message.reactions) {
      grouped.putIfAbsent(reaction.reaction, () => []).add(reaction.nick);
    }

    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: grouped.entries.map((entry) {
        final emoji = entry.key;
        final users = entry.value;

        return Material(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(13),
          child: InkWell(
            onTap: () => onReaction(emoji),
            borderRadius: BorderRadius.circular(13),
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: AppTheme.divider),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(emoji, style: const TextStyle(fontSize: 13)),
                  const SizedBox(width: 4),
                  Text(
                    '${users.length}',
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
      }).toList(),
    );
  }

  // ============================================================
  // FULLSCREEN IMAGE
  // ============================================================

  void _openFullScreenImage(BuildContext context, String url) {
    if (url.isEmpty) return;

    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: true,
        barrierColor: Colors.black,
        pageBuilder: (context, animation, secondaryAnimation) {
          return _FullScreenImagePage(url: url);
        },
        transitionsBuilder: (
            context,
            animation,
            secondaryAnimation,
            child,
            ) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 180),
      ),
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  String _formatTime(DateTime dateTime) {
    return DateFormat('HH:mm').format(dateTime.toLocal());
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
}

// ================================================================
// GLASS CONTEXT MENU
// ================================================================

class _GlassContextMenu extends StatelessWidget {
  final Message message;
  final bool isMy;
  final VoidCallback? onReply;
  final VoidCallback? onForward;
  final ValueChanged<String> onAction;

  const _GlassContextMenu({
    required this.message,
    required this.isMy,
    required this.onReply,
    required this.onForward,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
        child: Container(
          width: 220,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!message.isDeleted)
                _menuRow(
                  Icons.add_reaction_outlined,
                  AppStrings.t('add_reaction'),
                      () => onAction('add_reaction'),
                ),
              if (!message.isDeleted && message.hasFile)
                _menuRow(
                  Icons.download_rounded,
                  'Скачать',
                      () => onAction('download'),
                ),
              if (!message.isDeleted && onReply != null)
                _menuRow(
                  Icons.reply_rounded,
                  AppStrings.t('reply'),
                      () => onAction('reply'),
                ),
              if (!message.isDeleted && onForward != null)
                _menuRow(
                  Icons.forward_rounded,
                  AppStrings.t('forward'),
                      () => onAction('forward'),
                ),
              if (message.content.isNotEmpty)
                _menuRow(
                  Icons.copy_rounded,
                  AppStrings.t('copy'),
                      () => onAction('copy'),
                ),
              if (!message.isDeleted &&
                  message.isText &&
                  message.content.trim().isNotEmpty)
                _menuRow(
                  Icons.translate_rounded,
                  'Перевести',
                      () => onAction('translate'),
                ),
              if (isMy && message.isText)
                _menuRow(
                  Icons.edit_rounded,
                  AppStrings.t('edit'),
                      () => onAction('edit'),
                ),
              if (isMy)
                _menuRow(
                  Icons.delete_outline_rounded,
                  AppStrings.t('delete'),
                      () => onAction('delete'),
                  color: AppTheme.error,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuRow(
      IconData icon,
      String label,
      VoidCallback onTap, {
        Color? color,
      }) {
    final c = color ?? AppTheme.textPrimary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Icon(icon, color: color ?? AppTheme.primary, size: 20),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: c,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ================================================================
// EDIT MESSAGE DIALOG
// ================================================================

class _EditMessageDialog extends StatefulWidget {
  final String initialText;
  final ValueChanged<String> onSave;

  _EditMessageDialog({
    required this.initialText,
    required this.onSave,
  });

  @override
  State<_EditMessageDialog> createState() => _EditMessageDialogState();
}

class _EditMessageDialogState extends State<_EditMessageDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: AppTheme.primary.withValues(alpha: 0.10),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    Icons.edit_rounded,
                    color: AppTheme.primary,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    'Редактировать',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 1,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 15,
                height: 1.4,
              ),
              decoration: InputDecoration(
                hintText: 'Введите новый текст...',
                hintStyle: TextStyle(color: AppTheme.textMuted),
                filled: true,
                fillColor: AppTheme.surfaceLight,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(17),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(17),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(17),
                  borderSide: BorderSide(
                    color: AppTheme.primary.withValues(alpha: 0.55),
                    width: 1.3,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.textSecondary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: const Text(
                      'Отмена',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      final text = _controller.text.trim();
                      if (text.isEmpty) return;
                      widget.onSave(text);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primary,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    child: const Text(
                      'Сохранить',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================
// FULLSCREEN IMAGE PAGE
// ================================================================

class _FullScreenImagePage extends StatelessWidget {
  final String url;

  _FullScreenImagePage({required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5.0,
                panEnabled: true,
                scaleEnabled: true,
                child: Center(
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Colors.white54,
                            size: 64,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Не удалось загрузить этот контент',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              left: 10,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: EdgeInsets.all(11),
                    child: Icon(
                      Icons.close_rounded,
                      color: Colors.yellow,
                      size: 24,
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