import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

final typingStatusProvider = StateNotifierProvider<TypingStatusNotifier, Map<String, String>>(
  (ref) => TypingStatusNotifier(),
);

class TypingStatusNotifier extends StateNotifier<Map<String, String>> {
  TypingStatusNotifier() : super(const {});

  final Map<String, Map<int, String>> _typingUsers = {};
  final Map<String, Timer> _timers = {};

  void handleEvent(Map<String, dynamic> event) {
    if (event['type'] != 'typing') return;

    final roomCode = event['room_code']?.toString() ?? '';
    final userId = int.tryParse(event['user_id']?.toString() ?? '');
    final nick = event['nick']?.toString().trim() ?? '';
    if (roomCode.isEmpty || userId == null || userId <= 0) return;

    final timerKey = '$roomCode:$userId';
    _timers.remove(timerKey)?.cancel();

    final users = _typingUsers.putIfAbsent(roomCode, () => {});
    if (event['state']?.toString() == 'stop' || nick.isEmpty) {
      users.remove(userId);
    } else {
      users[userId] = nick;
      _timers[timerKey] = Timer(const Duration(seconds: 5), () {
        _typingUsers[roomCode]?.remove(userId);
        _timers.remove(timerKey);
        _publishRoom(roomCode);
      });
    }

    _publishRoom(roomCode);
  }

  void _publishRoom(String roomCode) {
    final names = _typingUsers[roomCode]?.values.toList(growable: false) ?? const [];
    final next = Map<String, String>.from(state);

    if (names.isEmpty) {
      next.remove(roomCode);
      _typingUsers.remove(roomCode);
    } else {
      next[roomCode] = names.join(', ');
    }

    state = next;
  }

  @override
  void dispose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    _typingUsers.clear();
    super.dispose();
  }
}
