import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/app_haptics.dart';
import '../../../shared/widgets/user_avatar.dart';

import '../../../config/app_theme.dart';
import '../../../config/app_localizations.dart';
import '../../../core/api/api_client.dart';

class BotsScreen extends StatefulWidget {
  BotsScreen({super.key});

  @override
  State<BotsScreen> createState() => _BotsScreenState();
}

class _BotsScreenState extends State<BotsScreen> {
  final ApiClient _api = ApiClient();
  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _nickController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  List<Map<String, dynamic>> _bots = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _api.dispose();
    _nickController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final bots = await _api.getBots();
      if (!mounted) return;
      setState(() {
        _bots = bots;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _showToken(String token, String title) async {
    if (!mounted || token.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SelectableText(token),
        actions: [
          TextButton(
            onPressed: () async {
              AppHaptics.selection();
              await Clipboard.setData(ClipboardData(text: token));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(AppStrings.t('token_copied'))),
                );
              }
            },
            child: Text(AppStrings.t('copy_token')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppStrings.t('close')),
          ),
        ],
      ),
    );
  }

  Future<void> _changeBotAvatar(Map<String, dynamic> bot) async {
    final botId = int.tryParse(bot['id']?.toString() ?? '');
    if (botId == null || _busy) return;
    AppHaptics.light();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 8, 18, 22),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(AppStrings.t('bot_avatar'), style: TextStyle(color: AppTheme.textPrimary, fontSize: 18, fontWeight: FontWeight.w800)),
            SizedBox(height: 14),
            ListTile(leading: Icon(Icons.photo_library_rounded, color: AppTheme.primary), title: Text(AppStrings.t('choose_gallery')), onTap: () { AppHaptics.selection(); Navigator.pop(ctx, ImageSource.gallery); }),
            ListTile(leading: Icon(Icons.photo_camera_rounded, color: AppTheme.primary), title: Text(AppStrings.t('take_photo')), onTap: () { AppHaptics.selection(); Navigator.pop(ctx, ImageSource.camera); }),
          ]),
        ),
      ),
    );
    if (source == null) return;
    try {
      final picked = await _imagePicker.pickImage(source: source, imageQuality: 86, maxWidth: 1024, maxHeight: 1024);
      if (picked == null) return;
      setState(() => _busy = true);
      final uploaded = await _api.uploadFile(File(picked.path));
      final url = uploaded['url']?.toString();
      if (url == null || url.isEmpty) throw Exception('Сервер не вернул URL изображения');
      await _api.updateBot(botId: botId, avatar: url);
      await _load();
      AppHaptics.success();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Аватар бота обновлён')));
    } catch (error) {
      AppHaptics.error();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось изменить аватар: $error')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createBot() async {
    AppHaptics.light();
    _nickController.clear();
    _usernameController.clear();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppStrings.t('create_bot')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nickController,
              maxLength: 40,
              decoration: InputDecoration(labelText: AppStrings.t('bot_name')),
            ),
            TextField(
              controller: _usernameController,
              decoration: InputDecoration(
                labelText: 'Username (необязательно)',
                prefixText: 'bot_',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () { AppHaptics.selection(); Navigator.pop(dialogContext, false); }, child: Text(AppStrings.t('cancel'))),
          FilledButton(onPressed: () { AppHaptics.medium(); Navigator.pop(dialogContext, true); }, child: Text(AppStrings.t('create'))),
        ],
      ),
    );
    if (confirmed != true) return;
    final nick = _nickController.text.trim();
    if (nick.isEmpty) return;

    setState(() => _busy = true);
    try {
      final result = await _api.createBot(
        nick: nick,
        username: _usernameController.text.trim(),
      );
      final token = result['token']?.toString() ?? '';
      await _load();
      if (token.isNotEmpty) await _showToken(token, 'Токен нового бота');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось создать бота: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _regenerateToken(Map<String, dynamic> bot) async {
    AppHaptics.light();
    final id = int.tryParse(bot['id']?.toString() ?? '');
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppStrings.t('regenerate_token')),
        content: Text('Старый токен сразу перестанет работать. Обнови его в коде бота.'),
        actions: [
          TextButton(onPressed: () { AppHaptics.selection(); Navigator.pop(dialogContext, false); }, child: Text(AppStrings.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text('Перевыпустить')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final result = await _api.updateBot(botId: id, regenerateToken: true);
      await _load();
      final token = result['token']?.toString() ?? '';
      if (token.isNotEmpty) await _showToken(token, 'Новый токен бота');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось перевыпустить токен: $error')),
        );
      }
    }
  }

  Future<void> _deleteBot(Map<String, dynamic> bot) async {
    AppHaptics.light();
    final id = int.tryParse(bot['id']?.toString() ?? '');
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppStrings.t('delete_bot_confirm')),
        content: Text('Бот и связанные с ним чаты будут удалены.'),
        actions: [
          TextButton(onPressed: () { AppHaptics.selection(); Navigator.pop(dialogContext, false); }, child: Text(AppStrings.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () { AppHaptics.error(); Navigator.pop(dialogContext, true); },
            child: Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _api.deleteBot(id);
      if (!mounted) return;
      setState(() => _bots.removeWhere((item) => item['id'].toString() == id.toString()));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось удалить бота: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppStrings.t('my_bots')),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        actions: [
          IconButton(
            onPressed: _busy ? null : _createBot,
            tooltip: 'Создать бота',
            icon: Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.background,
              AppTheme.background,
            ],
          ),
        ),
        child: _loading
          ? Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: Text('Повторить')),
                    ],
                  ),
                )
              : _bots.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.smart_toy_outlined, size: 52, color: AppTheme.textMuted),
                          SizedBox(height: 12),
                          Text(AppStrings.t('bot_created'), style: TextStyle(color: AppTheme.textSecondary)),
                          SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: _busy ? null : _createBot,
                            icon: Icon(Icons.add_rounded),
                            label: Text(AppStrings.t('create_bot')),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      itemCount: _bots.length,
                      itemBuilder: (context, index) {
                        final bot = _bots[index];
                        final nick = bot['nick']?.toString() ?? 'Bot';
                        final login = bot['login']?.toString() ?? '';
                        final avatar = (bot['avatar'] ?? bot['avatar_url'])?.toString();
                        return Container(
                          margin: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppTheme.glass,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: AppTheme.glassBorder),
                          ),
                          child: ListTile(
                            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            leading: UserAvatar(avatarUrl: avatar, name: nick, size: 52, showOnlineIndicator: false),
                            title: Text(nick, style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.textPrimary)),
                            subtitle: Text('@$login · ${bot['token_prefix'] ?? 'токен не создан'}', maxLines: 1, overflow: TextOverflow.ellipsis),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                AppHaptics.selection();
                                if (value == 'avatar') _changeBotAvatar(bot);
                                if (value == 'token') _regenerateToken(bot);
                                if (value == 'delete') _deleteBot(bot);
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(value: 'avatar', child: Row(children: [Icon(Icons.image_rounded, size: 18), SizedBox(width: 10), Text(AppStrings.t('change_avatar'))])),
                                PopupMenuItem(value: 'token', child: Row(children: [Icon(Icons.key_rounded, size: 18), SizedBox(width: 10), Text(AppStrings.t('regenerate_token'))])),
                                PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline_rounded, size: 18, color: AppTheme.error), SizedBox(width: 10), Text(AppStrings.t('delete_bot'), style: TextStyle(color: AppTheme.error))])),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
      ),
      floatingActionButton: _bots.isNotEmpty
          ? FloatingActionButton(
              onPressed: _busy ? null : _createBot,
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.black,
              child: Icon(Icons.add_rounded),
            )
          : null,
    );
  }
}
