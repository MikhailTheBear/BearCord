
// lib/features/rooms/widgets/room_item.dart

import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';
import '../../../config/app_localizations.dart';
import '../../../core/models/room.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../../core/services/app_haptics.dart';

class RoomItem extends StatelessWidget {
final Room room;
final VoidCallback onTap;
final ValueChanged<String>? onAction;

RoomItem({
super.key,
required this.room,
required this.onTap,
this.onAction,
});

@override
Widget build(BuildContext context) {
final bool hasUnread = room.hasUnread;
final bool isBotRoom = room.isBotRoom || (room.isDm && room.participant?.isBot == true);
final bool isSaved = room.isSaved;
final palette = Theme.of(context).colorScheme;

return Material(
color: hasUnread
    ? palette.primary.withValues(alpha: 0.055)
    : Colors.transparent,
child: InkWell(
onTap: () {
  AppHaptics.selection();
  onTap();
},
splashColor: palette.primary.withValues(alpha: 0.09),
highlightColor: palette.primary.withValues(alpha: 0.055),
child: Padding(
padding: EdgeInsets.symmetric(
horizontal: 16,
vertical: 10,
),
child: Row(
children: [
// ============================================================
// AVATAR
// ============================================================

Stack(clipBehavior: Clip.none, children: [
  if (isSaved)
    CircleAvatar(radius: 27, backgroundColor: Color(0xFF5B8DEF).withValues(alpha: .16), child: Icon(Icons.bookmark_rounded, color: Color(0xFF5B8DEF), size: 25))
  else
    UserAvatar(avatarUrl: room.displayAvatar, name: room.displayName, size: 54, isOnline: !isBotRoom && room.isOnline),
  if (isBotRoom)
    Positioned(right: -3, bottom: -3, child: Container(
      width: 21, height: 21,
      decoration: BoxDecoration(color: palette.primary, shape: BoxShape.circle, border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2)),
      child: Icon(Icons.smart_toy_rounded, size: 11, color: Colors.black),
    )),
]),

SizedBox(width: 13),

// ============================================================
// CONTENT
// ============================================================

Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
// ------------------------------------------------------
// NAME + ONLINE / UNREAD
// ------------------------------------------------------

Row(
crossAxisAlignment: CrossAxisAlignment.center,
children: [
Expanded(
child: Text(
room.displayName,
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: TextStyle(
color: palette.onSurface,
fontSize: 16,
fontWeight: hasUnread
? FontWeight.w700
    : FontWeight.w600,
letterSpacing: -0.1,
),
),
),

if (isSaved) ...[SizedBox(width: 7), _RoomTypePill(label: 'SAVED', color: Color(0xFF5B8DEF))] else if (isBotRoom) ...[
SizedBox(width: 7),
Container(
padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(6)),
child: Text('BOT', style: TextStyle(color: palette.primary, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.6)),
),
] else if (room.isDm && !isBotRoom && room.isOnline) ...[
SizedBox(width: 7),
Container(
width: 7,
height: 7,
decoration: BoxDecoration(
color: AppTheme.online,
shape: BoxShape.circle,
),
),
],
],
),

SizedBox(height: 5),

// ------------------------------------------------------
// SUBTITLE + UNREAD COUNT
// ------------------------------------------------------

Row(
children: [
Expanded(
child: Text(
isSaved
? 'Личные заметки и пересланные сообщения'
: isBotRoom
? '@${room.participant?.login ?? room.code}'
: room.isDm
? (room.isOnline ? 'В сети' : 'Личный чат')
: 'Групповой чат',
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: TextStyle(
color: room.isDm && !isBotRoom && room.isOnline
? AppTheme.online.withValues(alpha: 0.85)
    : AppTheme.textMuted,
fontSize: 13,
fontWeight: FontWeight.w500,
),
),
),

if (hasUnread) ...[
SizedBox(width: 8),

Container(
constraints: BoxConstraints(
minWidth: 22,
minHeight: 22,
),
padding: EdgeInsets.symmetric(
horizontal: 6,
),
alignment: Alignment.center,
decoration: BoxDecoration(
color: palette.primary,
borderRadius: BorderRadius.circular(11),
),
child: Text(
room.unreadCount > 99
? '99+'
    : '${room.unreadCount}',
style: TextStyle(
color: Colors.black,
fontSize: 11,
fontWeight: FontWeight.w800,
height: 1,
),
),
),
],
],
),
],
),
),
if (onAction != null)
  PopupMenuButton<String>(
    tooltip: AppStrings.t('actions'),
    icon: Icon(Icons.more_vert_rounded, color: palette.onSurface.withValues(alpha: .55), size: 20),
    color: palette.surface,
    onSelected: (value) { AppHaptics.selection(); onAction!(value); },
    itemBuilder: (_) => [
      PopupMenuItem(value: 'open', child: Text(AppStrings.t('open_chat'))),
      if (isBotRoom) PopupMenuItem(value: 'bot_manage', child: Text(AppStrings.t('manage_bots'))),
      if (!isSaved && room.isGroup) PopupMenuItem(value: 'leave', child: Text(AppStrings.t('leave_group'))),
      if (!isSaved && !room.isGroup) PopupMenuItem(value: 'hide', child: Text(AppStrings.t('close_chat'))),
    ],
  ),
],
),
),
),
);
}
}

class _RoomTypePill extends StatelessWidget {
  final String label;
  final Color color;
  _RoomTypePill({required this.label, required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(7)),
    child: Text(label, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: .5)),
  );
}

