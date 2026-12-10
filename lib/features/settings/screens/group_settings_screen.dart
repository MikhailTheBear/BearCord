import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';
import '../../../config/app_localizations.dart';
import '../../../core/api/api_client.dart';
import '../../../core/models/room.dart';

class GroupSettingsScreen extends StatefulWidget {
  final Room room;
  final int currentUserId;

  GroupSettingsScreen({
    super.key,
    required this.room,
    required this.currentUserId,
  });

  @override
  State<GroupSettingsScreen> createState() => _GroupSettingsScreenState();
}

class _GroupSettingsScreenState extends State<GroupSettingsScreen> {
  final ApiClient _api = ApiClient();
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  bool _saving = false;
  late final List<Participant> _members;

  bool get _isOwner => widget.room.ownerId == widget.currentUserId;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.room.name ?? '');
    _codeController = TextEditingController(text: widget.room.code);
    _members = List<Participant>.of(widget.room.participants);
  }

  @override
  void dispose() {
    _api.dispose();
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final code = _codeController.text.trim();
    if (name.isEmpty || code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Название и код не должны быть пустыми')),
      );
      return;
    }

    final nameChanged = name != (widget.room.name ?? '');
    final codeChanged = code != widget.room.code;
    if (!nameChanged && !codeChanged) {
      Navigator.pop(context, false);
      return;
    }

    setState(() => _saving = true);
    try {
      await _api.manageGroup(
        code: widget.room.code,
        name: name == (widget.room.name ?? '') ? null : name,
        newCode: code == widget.room.code ? null : code,
      );
      if (!mounted) return;
      final codeChanged = code != widget.room.code;
      Navigator.pop(context, codeChanged);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _kick(Participant member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppStrings.t('exclude_member')),
        content: Text('Пользователь ${member.nick} больше не сможет писать в эту группу.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(AppStrings.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppStrings.t('exclude')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _api.manageGroup(code: widget.room.code, kickUserId: member.id);
      if (!mounted) return;
      setState(() => _members.removeWhere((item) => item.id == member.id));
      Navigator.pop(context, false);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось исключить участника: $error')),
      );
    }
  }

  Future<void> _addBot() async {
    try {
      final bots = await _api.getBots();
      if (!mounted) return;
      if (bots.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Сначала создай бота в настройках аккаунта')),
        );
        return;
      }
      final selected = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        backgroundColor: AppTheme.surface,
        builder: (sheetContext) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(title: Text(AppStrings.t('add_own_bot'))),
              for (final bot in bots)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.surfaceLight,
                    child: Icon(Icons.smart_toy_rounded, color: AppTheme.primary),
                  ),
                  title: Text(bot['nick']?.toString() ?? 'Bot'),
                  subtitle: Text('@${bot['login'] ?? ''}'),
                  onTap: () => Navigator.pop(sheetContext, bot),
                ),
            ],
          ),
        ),
      );
      if (selected == null) return;
      final botUserId = int.tryParse(selected['user_id']?.toString() ?? '');
      if (botUserId == null) return;
      await _api.addBotToGroup(code: widget.room.code, botUserId: botUserId);
      if (!mounted) return;
      Navigator.pop(context, false);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось добавить бота: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = _members;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: Text(AppStrings.t('group_info'))),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          if (_isOwner) ...[
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.glassBorder),
              ),
              child: Column(
                children: [
                  TextField(
                    controller: _nameController,
                    maxLength: 50,
                    decoration: InputDecoration(labelText: AppStrings.t('group_name')),
                  ),
                  TextField(
                    controller: _codeController,
                    maxLength: 50,
                    decoration: InputDecoration(labelText: AppStrings.t('invite_code')),
                  ),
                  SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(AppStrings.t('save_changes')),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _addBot,
              icon: Icon(Icons.smart_toy_rounded),
              label: Text(AppStrings.t('add_own_bot')),
            ),
          ],
          SizedBox(height: 18),
          Text(
            'Участники · ${widget.room.memberCount == 0 ? members.length : widget.room.memberCount}',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
          SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.glassBorder),
            ),
            child: Column(
              children: [
                for (var index = 0; index < members.length; index++) ...[
                  if (index > 0) Divider(height: 1, indent: 68),
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.surfaceLight,
                      backgroundImage: members[index].avatar != null && members[index].avatar!.isNotEmpty
                          ? NetworkImage(members[index].avatar!)
                          : null,
                      child: members[index].avatar == null || members[index].avatar!.isEmpty
                          ? Text(
                              ((members[index].nick.isNotEmpty ? members[index].nick : members[index].login).isNotEmpty
                                  ? (members[index].nick.isNotEmpty ? members[index].nick : members[index].login).substring(0, 1).toUpperCase()
                                  : '?'),
                              style: TextStyle(color: AppTheme.primary),
                            )
                          : null,
                    ),
                    title: Text(members[index].nick.isNotEmpty ? members[index].nick : members[index].login),
                    subtitle: Text(members[index].isBot ? 'Бот · @${members[index].login}' : '@${members[index].login}'),
                    trailing: _isOwner && members[index].id != widget.currentUserId
                        ? IconButton(
                            tooltip: AppStrings.t('exclude'),
                            onPressed: () => _kick(members[index]),
                            icon: Icon(Icons.person_remove_alt_1_rounded, color: AppTheme.error),
                          )
                        : null,
                  ),
                ],
                if (members.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(AppStrings.t('participants_unavailable'), style: TextStyle(color: AppTheme.textMuted)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
