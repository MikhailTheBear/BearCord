// lib/features/chat/widgets/message_input.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:camerawesome/camerawesome_plugin.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../../../config/app_localizations.dart';
import '../../../config/app_theme.dart';
import '../../../core/services/app_haptics.dart';

class MessageInput extends StatefulWidget {
  final TextEditingController controller;
  final Function(String) onSend;
  final Function(String) onSendGif;
  final Function(String) onSendFile;
  final String roomCode;
  final ValueChanged<String>? onTypingChanged;

  MessageInput({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onSendGif,
    required this.onSendFile,
    required this.roomCode,
    this.onTypingChanged,
  });

  @override
  State<MessageInput> createState() => _MessageInputState();
}

class _MessageInputState extends State<MessageInput> {

  final LayerLink _formatLink = LayerLink();
  OverlayEntry? _formatOverlay;
  final ImagePicker _picker = ImagePicker();

  bool get _hasText => widget.controller.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _formatOverlay?.remove();
    _formatOverlay = null;
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) {
      setState(() {});
      widget.onTypingChanged?.call(widget.controller.text);
    }
  }



  void _applyFormatting(String format) {
    final controller = widget.controller;
    final selection = controller.selection;
    final text = controller.text;
    final hasSelection = selection.isValid && !selection.isCollapsed;
    final start = hasSelection ? selection.start : text.length;
    final end = hasSelection ? selection.end : text.length;
    final selected = hasSelection ? text.substring(start, end) : '';

    late String before;
    late String after;
    late String placeholder;
    switch (format) {
      case 'bold':
        before = '**';
        after = '**';
        placeholder = 'жирный текст';
        break;
      case 'italic':
        before = '*';
        after = '*';
        placeholder = 'курсив';
        break;
      case 'spoiler':
        before = '||';
        after = '||';
        placeholder = 'Спойлер';
        break;
      case 'strike':
        before = '~~';
        after = '~~';
        placeholder = 'зачёркнутый текст';
        break;
      case 'code':
        before = '`';
        after = '`';
        placeholder = 'код';
        break;
      case 'codeblock':
        before = '```\n';
        after = '\n```';
        placeholder = 'код';
        break;
      case 'quote':
        before = '> ';
        after = '';
        placeholder = 'цитата';
        break;
      case 'link':
        before = '[';
        after = '](https://)';
        placeholder = 'текст ссылки';
        break;
      case 'math':
        before = r'\(';
        after = r'\)';
        placeholder = r'x^2 + y^2 = z^2';
        break;
      default:
        return;
    }

    final content = selected.isNotEmpty ? selected : placeholder;
    final replacement = '$before$content$after';
    controller.value = TextEditingValue(
      text: text.replaceRange(start, end, replacement),
      selection: TextSelection.collapsed(
        offset: start + before.length + content.length,
      ),
    );
  }

  void _sendMessage() {
    final text = widget.controller.text.trim();
    if (text.isEmpty) return;

    AppHaptics.light();
    widget.onSend(text);
    widget.controller.clear();
  }

  // ============================================================
  // ADD MENU
  // ============================================================

  void _showAddMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return _AddMenu(
          onGif: () {
            Navigator.pop(sheetContext);
            _showGifSearch();
          },
          onGallery: () {
            Navigator.pop(sheetContext);
            _pickImage();
          },
          onCamera: () {
            Navigator.pop(sheetContext);
            _openAwesomeCamera();
          },
          onFile: () {
            Navigator.pop(sheetContext);
            _pickFile();
          },
        );
      },
    );
  }


  void _showFormatMenu() {
    if (_formatOverlay != null) {
      _formatOverlay!.remove();
      _formatOverlay = null;
      return;
    }

    final overlay = Overlay.of(context);
    _formatOverlay = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            // Тап вне меню — закрыть
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () {
                  _formatOverlay?.remove();
                  _formatOverlay = null;
                },
              ),
            ),
            // Само меню над кнопкой «A»
            CompositedTransformFollower(
              link: _formatLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.topLeft,
              followerAnchor: Alignment.bottomLeft,
              offset: const Offset(0, -8),
              child: Material(
                color: Colors.transparent,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.85 + 0.15 * value,
                        alignment: Alignment.bottomLeft,
                        child: child,
                      ),
                    );
                  },
                  child: _GlassFormatMenu(
                    onSelect: (value) {
                      _formatOverlay?.remove();
                      _formatOverlay = null;
                      _applyFormatting(value);
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_formatOverlay!);
  }



  // ============================================================
  // IMAGE
  // ============================================================

  Future<void> _pickImage() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );

      if (file == null) return;

      widget.onSendFile(file.path);
    } catch (_) {
      if (mounted) {
        _showError('Не удалось выбрать изображение');
      }
    }
  }

  // ============================================================
  // CAMERA
  // ============================================================

  Future<void> _openAwesomeCamera() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (cameraContext) => Scaffold(
          backgroundColor: Colors.black,
          body: _AwesomeCameraWrapper(
            onDone: (path) => Navigator.pop(cameraContext, path),
            onCancel: () => Navigator.pop(cameraContext),
          ),
        ),
      ),
    );

    if (result != null) {
      widget.onSendFile(result);
    }
  }

  // ============================================================
  // FILE
  // ============================================================

  Future<void> _pickFile() async {
    try {
      // pickFile() возвращает PlatformFile?, при отмене — null
      final file = await FilePicker.pickFile();

      if (file == null) return;

      if (file.path == null) {
        _showError('Не удалось получить файл');
        return;
      }

      widget.onSendFile(file.path!);
    } catch (_) {
      if (mounted) {
        _showError('Не удалось выбрать файл');
      }
    }
  }

  // ============================================================
  // ERROR
  // ============================================================

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error_outline_rounded, color: Colors.white),
              SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: AppTheme.error,
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      );
  }

  // ============================================================
  // GIF SEARCH
  // ============================================================

  void _showGifSearch() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: GifSearchBottomSheet(
            onSelect: (url) {
              widget.onSendGif(url);
              Navigator.pop(sheetContext);
            },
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
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: EdgeInsets.fromLTRB(
            10,
            8,
            10,
            bottomPadding > 0 ? 8 : 10,
          ),
          decoration: BoxDecoration(
            color: AppTheme.surface.withValues(alpha: 0.72),
            border: Border(
              top: BorderSide(color: AppTheme.glassBorderStrong, width: 0.7),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: AppTheme.isLight ? .05 : .18),
                blurRadius: 24,
                offset: Offset(0, -8),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.glassLight,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppTheme.glassBorderStrong,
                          width: 0.8,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _CapsuleIconButton(
                                icon: Icons.attach_file_rounded,
                                tooltip: AppStrings.t('attachments'),
                                onTap: _showAddMenu,
                                size: compact ? 40 : 44,
                              ),
                              CompositedTransformTarget(
                                link: _formatLink,
                                child: _CapsuleIconButton(
                                  icon: Icons.text_format_rounded,
                                  tooltip: 'Форматирование',
                                  onTap: _showFormatMenu,
                                  size: compact ? 40 : 44,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: compact ? 6 : 8),
                    Expanded(
                      child: AnimatedContainer(
                        duration: Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(
                            alpha: _hasText ? 0.075 : 0.055,
                          ),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: _hasText
                                ? AppTheme.primary.withValues(alpha: 0.55)
                                : Colors.white.withValues(alpha: 0.09),
                            width: _hasText ? 1.2 : 0.8,
                          ),
                          boxShadow: _hasText
                              ? [
                            BoxShadow(
                              color: AppTheme.primary.withValues(alpha: 0.08),
                              blurRadius: 14,
                            ),
                          ]
                              : null,
                        ),
                        child: TextField(
                          controller: widget.controller,
                          minLines: 1,
                          maxLines: 6,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.newline,
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: compact ? 14 : 15,
                          ),
                          decoration: InputDecoration(
                            hintText: AppStrings.t('message_placeholder'),
                            hintStyle: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: compact ? 14 : 15,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: compact ? 14 : 16,
                              vertical: 11,
                            ),
                          ),
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                    ),
                    SizedBox(width: compact ? 6 : 8),
                    AnimatedScale(
                      scale: _hasText ? 1.0 : 0.88,
                      duration: Duration(milliseconds: 180),
                      curve: Curves.easeOutBack,
                      child: _GlassCircleButton(
                        icon: Icons.arrow_upward_rounded,
                        onPressed: _hasText ? _sendMessage : null,
                        tooltip: AppStrings.t('send'),
                        filled: true,
                        size: compact ? 40 : 44,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// MEDIA PREVIEW SCREEN
// ============================================================

class _MediaPreviewScreen extends StatelessWidget {
  final String filePath;

  const _MediaPreviewScreen({required this.filePath});

  bool get _isVideo {
    final lower = filePath.toLowerCase();
    return lower.endsWith('.mp4') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.m4v') ||
        lower.endsWith('.3gp');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context, false),
        ),
        title: Text(
          _isVideo ? AppStrings.t('video_mode') : AppStrings.t('photo_mode'),
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                backgroundColor: AppTheme.primary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                AppStrings.t('send'),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: _isVideo
            ? _VideoPreview(filePath: filePath)
            : Image.file(File(filePath), fit: BoxFit.contain),
      ),
    );
  }
}

class _VideoPreview extends StatefulWidget {
  final String filePath;

  const _VideoPreview({required this.filePath});

  @override
  State<_VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<_VideoPreview> {
  late final VideoPlayerController _controller;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.filePath));
    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() => _initialized = true);
      _controller.setLooping(true);
      _controller.play();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return GestureDetector(
      onTap: () {
        setState(() {
          _controller.value.isPlaying ? _controller.pause() : _controller.play();
        });
      },
      child: AspectRatio(
        aspectRatio: _controller.value.aspectRatio,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            VideoPlayer(_controller),
            if (!_controller.value.isPlaying)
              const Center(
                child: Icon(
                  Icons.play_circle_fill_rounded,
                  color: Colors.white70,
                  size: 72,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// GLASS ADD MENU
// ============================================================

class _AddMenu extends StatelessWidget {
  final VoidCallback onGif;
  final VoidCallback onGallery;
  final VoidCallback onCamera;
  final VoidCallback onFile;

  _AddMenu({
    required this.onGif,
    required this.onGallery,
    required this.onCamera,
    required this.onFile,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      minimum: EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 30,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 7, vertical: 7),
              decoration: BoxDecoration(
                color: AppTheme.glass,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppTheme.glassBorderStrong),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _AddAction(
                      icon: Icons.gif_box_rounded,
                      label: 'GIF',
                      onTap: onGif,
                    ),
                  ),
                  Expanded(
                    child: _AddAction(
                      icon: Icons.photo_rounded,
                      label: AppStrings.t('photo'),
                      onTap: onGallery,
                    ),
                  ),
                  Expanded(
                    child: _AddAction(
                      icon: Icons.camera_alt_rounded,
                      label: AppStrings.t('camera'),
                      onTap: onCamera,
                    ),
                  ),
                  Expanded(
                    child: _AddAction(
                      icon: Icons.insert_drive_file_rounded,
                      label: AppStrings.t('file'),
                      onTap: onFile,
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
// ATTACHMENT ITEM
// ============================================================

class _AddAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  _AddAction({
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
          padding: EdgeInsets.symmetric(vertical: 9),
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
              SizedBox(height: 4),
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

// ============================================================
// GLASS CIRCLE BUTTON
// ============================================================

class _GlassCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final bool filled;
  final double size;

  _GlassCircleButton({
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.filled = false,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null;

    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: filled
                ? (isDisabled ? AppTheme.glassLight : AppTheme.primary)
                : AppTheme.glassLight,
            shape: CircleBorder(),
            child: InkWell(
              onTap: onPressed,
              customBorder: CircleBorder(),
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  icon,
                  color: filled && !isDisabled
                      ? Colors.black
                      : AppTheme.textSecondary,
                  size: size * 0.52,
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
// GIF SEARCH
// ============================================================

class GifSearchBottomSheet extends StatefulWidget {
  final Function(String) onSelect;

  GifSearchBottomSheet({
    super.key,
    required this.onSelect,
  });

  @override
  State<GifSearchBottomSheet> createState() => _GifSearchBottomSheetState();
}

class _GifSearchBottomSheetState extends State<GifSearchBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  List<Map<String, String>> _gifs = [];
  bool _isLoading = false;
  String? _error;

  static const String _apiKey = 'jhD82EyTF3FvkN0RVgecuiCODExwGLVz';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();

    if (value.trim().isEmpty) {
      setState(() {
        _gifs = [];
        _error = null;
      });
      return;
    }

    _debounce = Timer(
      Duration(milliseconds: 500),
          () => _searchGif(value),
    );
  }

  Future<void> _searchGif(String query) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return;



    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final uri = Uri.https(
        'api.giphy.com',
        '/v1/gifs/search',
        {
          'api_key': _apiKey,
          'q': trimmedQuery,
          'limit': '30',
          'rating': 'g',
          'lang': 'ru',
        },
      );

      final response = await http.get(uri);
      if (!mounted) return;

      if (response.statusCode != 200) {
        setState(() {
          _isLoading = false;
          _error = 'GIPHY вернул ошибку ${response.statusCode}';
        });
        return;
      }

      final data = jsonDecode(response.body);
      final rawGifs = data['data'];

      if (rawGifs is! List) {
        setState(() {
          _gifs = [];
          _isLoading = false;
          _error = 'Некорректный ответ сервера';
        });
        return;
      }

      final gifs = <Map<String, String>>[];

      for (final item in rawGifs) {
        if (item is! Map) continue;

        final images = item['images'];
        if (images is! Map) continue;

        final preview = images['fixed_width_small'];
        final original = images['original'];

        String? previewUrl;
        String? originalUrl;

        if (preview is Map) {
          previewUrl = preview['url']?.toString();
        }
        if (original is Map) {
          originalUrl = original['url']?.toString();
        }

        if (previewUrl == null || originalUrl == null) continue;

        gifs.add({
          'preview': previewUrl,
          'url': originalUrl,
          'title': item['title']?.toString() ?? 'GIF',
        });
      }

      setState(() {
        _gifs = gifs;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Не удалось подключиться к GIPHY';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height;

    return ClipRRect(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          height: height * 0.78,
          decoration: BoxDecoration(
            color: AppTheme.glass,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: AppTheme.glassBorderStrong),
              left: BorderSide(color: AppTheme.glassBorderStrong),
              right: BorderSide(color: AppTheme.glassBorderStrong),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 30,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 10, 10),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.gif_box_rounded,
                        color: AppTheme.primary,
                        size: 24,
                      ),
                    ),
                    SizedBox(width: 10),
                    Text(
                      'GIF',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  onChanged: _onSearchChanged,
                  onSubmitted: (value) {
                    FocusScope.of(context).unfocus();
                    _searchGif(value);
                  },
                  textInputAction: TextInputAction.search,
                  style: TextStyle(color: AppTheme.textPrimary),
                  decoration: InputDecoration(
                    hintText: AppStrings.t('search_gif'),
                    hintStyle: TextStyle(color: AppTheme.textMuted),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: AppTheme.textMuted,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _gifs = [];
                          _error = null;
                        });
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppTheme.textMuted,
                      ),
                    )
                        : null,
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.055),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: AppTheme.glassBorderStrong,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: AppTheme.glassBorderStrong,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide(
                        color: AppTheme.primary.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: 12),
              Expanded(child: _buildGifContent()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGifContent() {
    if (_isLoading) {
      return Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 42, color: AppTheme.textMuted),
              SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => _searchGif(_searchController.text),
                child: Text(AppStrings.t('retry')),
              ),
            ],
          ),
        ),
      );
    }

    if (_gifs.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/blinking_logo.gif',
              width: 96,
              height: 96,
              fit: BoxFit.contain,
            ),
            SizedBox(height: 12),
            Text(
              AppStrings.t('gif_search_empty_title'),
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 5),
            Text(
              AppStrings.t('gif_search_empty_subtitle'),
              style: TextStyle(color: AppTheme.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 360 ? 2 : 3;

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(12, 4, 12, 20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
            childAspectRatio: 1.15,
          ),
          itemCount: _gifs.length,
          itemBuilder: (context, index) {
            final gif = _gifs[index];
            final preview = gif['preview'];
            final original = gif['url'];

            if (preview == null || original == null) {
              return SizedBox.shrink();
            }

            return GestureDetector(
              onTap: () => widget.onSelect(original),
              child: Hero(
                tag: 'gif_$index',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        preview,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return Container(
                            color: AppTheme.surfaceLight,
                            child: Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: AppTheme.surfaceLight,
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: AppTheme.textMuted,
                            ),
                          );
                        },
                      ),
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: Text(
                            'GIF',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ============================================================
// AWESOME CAMERA WRAPPER
// ============================================================

class _AwesomeCameraWrapper extends StatefulWidget {
  final ValueChanged<String> onDone;
  final VoidCallback onCancel;

  const _AwesomeCameraWrapper({
    required this.onDone,
    required this.onCancel,
  });

  @override
  State<_AwesomeCameraWrapper> createState() => _AwesomeCameraWrapperState();
}

class _AwesomeCameraWrapperState extends State<_AwesomeCameraWrapper> {
  StreamSubscription<MediaCapture?>? _sub;
  bool _processing = false;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _openPreview(MediaCapture mediaCapture) async {
    String? path;
    mediaCapture.captureRequest.when(
      single: (single) => path = single.file?.path,
      multiple: (multiple) => path = multiple.fileBySensor.values
          .map((f) => f?.path)
          .firstWhere((p) => p != null, orElse: () => null),
    );
    if (path == null) return;

    final confirmed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _MediaPreviewScreen(filePath: path!),
      ),
    );
    if (confirmed == true) {
      widget.onDone(path!);
    }
  }

  Future<void> _handleCapture(MediaCapture? event) async {
    if (event?.status != MediaCaptureStatus.success) return;
    if (_processing) return;
    _processing = true;

    String? path;
    event?.captureRequest.when(
      single: (single) => path = single.file?.path,
      multiple: (multiple) => path = multiple.fileBySensor.values
          .map((f) => f?.path)
          .firstWhere((p) => p != null, orElse: () => null),
    );

    if (path == null) {
      _processing = false;
      return;
    }

    final confirmed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _MediaPreviewScreen(filePath: path!),
      ),
    );

    if (confirmed == true) {
      widget.onDone(path!);
    } else {
      _processing = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return CameraAwesomeBuilder.custom(
      saveConfig: SaveConfig.photoAndVideo(
        initialCaptureMode: CaptureMode.photo,
      ),
      builder: (state, preview) {
        _sub ??= state.captureState$.listen(_handleCapture);

        return Stack(
          fit: StackFit.expand,
          children: [



            // Кнопка закрытия (слева сверху)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              left: 8,
              child: IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: widget.onCancel,
              ),
            ),

            // Вспышка (справа сверху)
            // Вспышка (справа сверху)
            Positioned(
              top: MediaQuery.of(context).padding.top + 8,
              right: 8,
              child: Tooltip(
                message: AppStrings.t('flash'),
                child: AwesomeFlashButton(state: state),
              ),
            ),

// Переключение камеры (справа, над кнопкой съёмки)
            Positioned(
              bottom: 90,
              right: 24,
              child: Tooltip(
                message: AppStrings.t('switch_camera'),
                child: AwesomeCameraSwitchButton(state: state),
              ),
            ),

            // Миниатюра последнего снимка (слева, над кнопкой съёмки)
            Positioned(
              bottom: 90,
              left: 24,
              child: StreamBuilder<MediaCapture?>(
                stream: state.captureState$,
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const SizedBox(width: 60, height: 60);
                  }
                  return SizedBox(
                    width: 60,
                    height: 60,
                    child: AwesomeMediaPreview(
                      mediaCapture: snapshot.data!,
                      onMediaTap: (mediaCapture) {
                        _openPreview(mediaCapture);
                      },
                    ),
                  );
                },
              ),
            ),

            // Кнопка съёмки/записи (по центру внизу)
            Positioned(
              bottom: 90,
              left: 0,
              right: 0,
              child: Center(
                child: IgnorePointer(
                  ignoring: _processing,
                  child: AwesomeCaptureButton(state: state),
                ),
              ),
            ),

            // Переключатель Фото / Видео (самый низ)
            // Переключатель Фото / Видео (самый низ, на русском)
            // Переключатель Фото / Видео (самый низ, на текущем языке)
            Positioned(
              bottom: 30,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ModeButton(
                        label: AppStrings.t('photo_mode'),
                        selected: state.captureMode == CaptureMode.photo,
                        onTap: () => state.setState(CaptureMode.photo),
                      ),
                      SizedBox(width: 4),
                      _ModeButton(
                        label: AppStrings.t('video_mode'),
                        selected: state.captureMode == CaptureMode.video,
                        onTap: () => state.setState(CaptureMode.video),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _CapsuleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  _CapsuleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              color: AppTheme.textSecondary,
              size: size * 0.52,
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassFormatMenu extends StatelessWidget {
  final ValueChanged<String> onSelect;

  const _GlassFormatMenu({required this.onSelect});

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
              _row('bold', Icons.format_bold_rounded, 'Жирный'),
              _row('italic', Icons.format_italic_rounded, 'Курсив'),
              _row('strike', Icons.format_strikethrough_rounded, 'Зачёркнутый'),
              _row('code', Icons.code_rounded, 'Код'),
              _row('spoiler', Icons.visibility_off_rounded, 'Спойлер'),
              _row('codeblock', Icons.data_object_rounded, 'Блок кода'),
              _row('quote', Icons.format_quote_rounded, 'Цитата'),
              _row('link', Icons.link_rounded, 'Ссылка'),
              _row('math', Icons.functions_rounded, 'LaTeX-формула'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String value, IconData icon, String label) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onSelect(value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Icon(icon, color: AppTheme.primary, size: 20),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: AppTheme.textPrimary,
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