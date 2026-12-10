import '../utils/media_url.dart';
class Room {
  final String code;
  final String? name;
  final String type;
  final String? avatar;

  final Participant? participant;
  final List<Participant> participants;
  final int ownerId;
  final int memberCount;

  final bool isOnline;
  final int unreadCount;

  const Room({
    required this.code,
    this.name,
    required this.type,
    this.avatar,
    this.participant,
    this.participants = const [],
    this.ownerId = 0,
    this.memberCount = 0,
    this.isOnline = false,
    this.unreadCount = 0,
  });

  // ============================================================
  // JSON → ROOM
  // ============================================================

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString(),
      type: json['type']?.toString() ?? 'group',
      avatar: MediaUrl.resolve(json['avatar']?.toString()),
      participant: json['participant'] is Map<String, dynamic>
          ? Participant.fromJson(json['participant'] as Map<String, dynamic>)
          : json['bot'] is Map<String, dynamic>
              ? Participant.fromJson(json['bot'] as Map<String, dynamic>)
              : null,
      participants: json['participants'] is List
          ? (json['participants'] as List)
              .whereType<Map>()
              .map((item) => Participant.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const [],
      ownerId: _parseInt(json['owner_id']),
      memberCount: _parseInt(json['member_count']),
      isOnline: json['is_online'] == true,
      unreadCount: _parseInt(json['unread_count']),
    );
  }

  // ============================================================
  // ROOM → JSON
  // ============================================================

  Map<String, dynamic> toJson() {
    return {
      'code': code,
      'name': name,
      'type': type,
      'avatar': avatar,
      'participant': participant?.toJson(),
      'participants': participants.map((item) => item.toJson()).toList(),
      'owner_id': ownerId,
      'member_count': memberCount,
      'is_online': isOnline,
      'unread_count': unreadCount,
    };
  }

  // ============================================================
  // УДОБНЫЕ GETTERS
  // ============================================================

  bool get isDm => type == 'dm';

  bool get isBotRoom => type == 'bot';

  bool get isGroup => type == 'group';

  bool get isSaved => type == 'saved';

  bool get hasUnread => unreadCount > 0;

  String get displayName {
    if (isSaved) return 'Сохранённое';

    // Для DM показываем ник собеседника
    if ((isDm || isBotRoom) && participant != null) {
      return participant!.nick.isNotEmpty
          ? participant!.nick
          : participant!.login;
    }

    // Для группы используем название
    if (name != null && name!.trim().isNotEmpty) {
      return name!.trim();
    }

    // Если названия нет — код комнаты
    return code;
  }

  String? get displayAvatar {
    if (isSaved) return null;

    // Для DM — аватар собеседника
    if ((isDm || isBotRoom) && participant != null) {
      return participant!.avatar;
    }

    // Для группы — аватар комнаты
    return avatar;
  }

  // ============================================================
  // COPY WITH
  // ============================================================

  Room copyWith({
    String? code,
    String? name,
    String? type,
    String? avatar,
    Participant? participant,
    List<Participant>? participants,
    int? ownerId,
    int? memberCount,
    bool? isOnline,
    int? unreadCount,
  }) {
    return Room(
      code: code ?? this.code,
      name: name ?? this.name,
      type: type ?? this.type,
      avatar: avatar ?? this.avatar,
      participant: participant ?? this.participant,
      participants: participants ?? this.participants,
      ownerId: ownerId ?? this.ownerId,
      memberCount: memberCount ?? this.memberCount,
      isOnline: isOnline ?? this.isOnline,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  // ============================================================
  // HELPERS
  // ============================================================

  static int _parseInt(dynamic value) {
    if (value is int) return value;

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  String toString() {
    return 'Room('
        'code: $code, '
        'name: $name, '
        'type: $type, '
        'participant: $participant, '
        'ownerId: $ownerId, '
        'memberCount: $memberCount, '
        'isOnline: $isOnline, '
        'unreadCount: $unreadCount'
        ')';
  }
}

// ============================================================
// PARTICIPANT — СОБЕСЕДНИК В DM
// ============================================================

class Participant {
  final int id;
  final String nick;
  final String login;
  final String? avatar;
  final String status;
  final bool verified;
  final bool isBot;
  final String? lastSeen;

  const Participant({
    required this.id,
    required this.nick,
    required this.login,
    this.avatar,
    this.status = 'offline',
    this.verified = false,
    this.isBot = false,
    this.lastSeen,
  });

  factory Participant.fromJson(Map<String, dynamic> json) {
    return Participant(
      id: _parseInt(json['id']),
      nick: json['nick']?.toString() ?? '',
      login: json['login']?.toString() ?? '',
      avatar: MediaUrl.resolve(json['avatar']?.toString()),
      status: json['status']?.toString() ?? 'offline',
      verified: json['verified'] == true,
      isBot: json['is_bot'] == true,
      lastSeen: json['last_seen']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nick': nick,
      'login': login,
      'avatar': avatar,
      'status': status,
      'verified': verified,
      'is_bot': isBot,
      'last_seen': lastSeen,
    };
  }

  bool get isOnline => status == 'online';

  static int _parseInt(dynamic value) {
    if (value is int) return value;

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  @override
  String toString() {
    return 'Participant('
        'id: $id, '
        'nick: $nick, '
        'login: $login, '
        'status: $status'
        ')';
  }
}