import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';
import '../../../config/app_localizations.dart';
import '../../../core/api/api_client.dart';

class BlockedUsersScreen extends StatefulWidget {
  BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final ApiClient _api = ApiClient();
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await _api.getBlockedUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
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

  Future<void> _unblock(Map<String, dynamic> user) async {
    final id = int.tryParse(user['id']?.toString() ?? '');
    if (id == null) return;
    try {
      await _api.unblockUser(id);
      if (!mounted) return;
      setState(() => _users.removeWhere((item) => item['id'].toString() == id.toString()));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Пользователь разблокирован')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось разблокировать: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(title: Text(AppStrings.t('blocked_users'))),
      body: _loading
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
              : _users.isEmpty
                  ? Center(
                      child: Text(
                        'Здесь пока никого нет',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _users.length,
                      separatorBuilder: (_, __) => Divider(height: 1, indent: 72),
                      itemBuilder: (context, index) {
                        final user = _users[index];
                        final nick = user['nick']?.toString().trim();
                        final login = user['login']?.toString() ?? '';
                        final title = (nick == null || nick.isEmpty) ? login : nick;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.surfaceLight,
                            child: Text(
                              title.isEmpty ? '?' : title.substring(0, 1).toUpperCase(),
                              style: TextStyle(color: AppTheme.primary),
                            ),
                          ),
                          title: Text(title),
                          subtitle: Text('@$login'),
                          trailing: TextButton(
                            onPressed: () => _unblock(user),
                            child: Text(AppStrings.t('unblock')),
                          ),
                        );
                      },
                    ),
    );
  }
}
