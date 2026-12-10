import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:livekit_client/livekit_client.dart' as lk;
import '../../../core/api/api_client.dart';
import '../../../core/services/call_sounds.dart';
import '../../../config/app_theme.dart';
import '../../../core/services/websocket_service.dart';

class DirectCallScreen extends StatefulWidget {
  static String? activeCallId;
  final int currentUserId;
  final int peerId;
  final String peerName;
  final String? peerAvatar;
  final String callId;
  final String media;
  final bool incoming;
  final String callerName;
  final String? callerAvatar;

  const DirectCallScreen({
    super.key,
    required this.currentUserId,
    required this.peerId,
    required this.peerName,
    required this.callId,
    required this.media,
    required this.incoming,
    this.peerAvatar,
    this.callerName = 'Пользователь',
    this.callerAvatar,
  });

  @override
  State<DirectCallScreen> createState() => _DirectCallScreenState();
}

class _DirectCallScreenState extends State<DirectCallScreen> {
  final WebSocketService _ws = WebSocketService.instance;
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  StreamSubscription<Map<String, dynamic>>? _events;
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  final List<RTCIceCandidate> _pendingIce = [];
  bool _accepted = false;
  bool _connecting = false;
  bool _connected = false;
  bool _muted = false;
  bool _cameraOff = false;
  bool _speaker = true;
  bool _ending = false;
  String _status = 'Подключение…';

  bool get _video => widget.media == 'video';

  @override
  void initState() {
    super.initState();
    DirectCallScreen.activeCallId = widget.callId;
    _initialize();
  }

  Future<void> _initialize() async {
    await _localRenderer.initialize();
    await _remoteRenderer.initialize();
    _events = _ws.events.listen(_handleEvent);
    if (!mounted) return;
    if (widget.incoming) {
      setState(() => _status = _video
          ? 'Входящий видеозвонок'
          : 'Входящий аудиозвонок');

      await CallSounds.incoming();
    } else {
      _accepted = true;
      await _startOutgoing();
    }
  }

  Map<String, dynamic> get _rtcConfig => {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      {'urls': 'stun:stun.cloudflare.com:3478'},
    ],
    'sdpSemantics': 'unified-plan',
    'iceCandidatePoolSize': 10,
  };

  Future<void> _createPeerConnection() async {
    if (_peerConnection != null) return;
    final pc = await createPeerConnection(_rtcConfig);
    _peerConnection = pc;
    pc.onIceCandidate = (candidate) {
      if (candidate.candidate == null) return;
      _send('ice', {'data': candidate.toMap()});
    };
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams.first;
        _remoteRenderer.srcObject = _remoteStream;
        if (mounted) setState(() {});
      }
    };
    pc.onConnectionState = (state) {
      if (!mounted) return;
      setState(() {
        _connected = state == RTCPeerConnectionState.RTCPeerConnectionStateConnected;
        if (_connected) {
          unawaited(CallSounds.stop());
          _status = 'На связи';
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnecting) {
          _status = 'Соединяем…';
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _status = 'Не удалось соединиться';
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          _status = 'Соединение прервано';
        }
      });
    };
  }

  Future<void> _getLocalMedia() async {
    if (_localStream != null) return;
    final stream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': _video ? {
        'facingMode': 'user',
        'width': {'ideal': 1280},
        'height': {'ideal': 720},
      } : false,
    });
    _localStream = stream;
    _localRenderer.srcObject = stream;
    for (final track in stream.getTracks()) {
      await _peerConnection!.addTrack(track, stream);
    }
  }

  Future<void> _startOutgoing() async {
    if (_connecting) return;
    setState(() {
      _connecting = true;
      _status = 'Вызов…';
    });
    try {
      if (!await _ws.ensureConnected(widget.currentUserId)) {
        throw Exception('Не удалось подключиться к серверу звонков');
      }
      await _createPeerConnection();
      await _getLocalMedia();
      final ringSent = _ws.sendCallSignal(
        toUserId: widget.peerId,
        action: 'ring',
        callId: widget.callId,
        media: widget.media,
        data: {'from_nick': widget.callerName, 'from_avatar': widget.callerAvatar ?? ''},
      );
      if (!ringSent) throw Exception('Нет соединения с сервером звонков');
      await CallSounds.stop();
      final offer = await _peerConnection!.createOffer();
      await _peerConnection!.setLocalDescription(offer);
      _send('offer', {'data': {'sdp': offer.sdp, 'type': offer.type}});
      if (mounted) setState(() => _status = 'Вызов…');
    } catch (e) {
      if (mounted) setState(() => _status = 'Ошибка: $e');
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _accept() async {
    if (_connecting || _accepted) return;
    setState(() {
      _connecting = true;
      _status = 'Подключаем микрофон…';
    });
    try {
      if (!await _ws.ensureConnected(widget.currentUserId)) {
        throw Exception('Не удалось подключиться к серверу звонков');
      }
      await _createPeerConnection();
      await _getLocalMedia();
      _accepted = true;
      _send('resume');
      if (mounted) setState(() => _status = 'Соединяем…');
    } catch (e) {
      if (mounted) setState(() => _status = 'Не удалось включить микрофон: $e');
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  void _handleEvent(Map<String, dynamic> event) {
    if (event['type'] == 'call_error' &&
        (event['call_id'] == null || '${event['call_id']}' == widget.callId)) {
      _finish(sendSignal: false, message: 'Ошибка звонка: ${event['error'] ?? 'unknown'}');
      return;
    }
    if (event['type'] != 'call_signal' || '${event['call_id']}' != widget.callId) return;
    if (event['to_user_id'] != null && int.tryParse('${event['to_user_id']}') != widget.currentUserId) return;
    switch (event['action']) {
      case 'offer':
        if (_accepted) _handleOffer(event['data']);
        break;
      case 'answer':
        unawaited(CallSounds.stop());
        _handleAnswer(event['data']);
        break;
      case 'ice':
        _handleIce(event['data']);
        break;
      case 'resume':
        unawaited(CallSounds.stop());
        if (!widget.incoming && _accepted) _restartOffer();
        break;
      case 'reject':
      case 'busy':
      case 'timeout':
        _finish(sendSignal: false, message: event['action'] == 'reject' ? 'Звонок отклонён' : 'Звонок завершён');
        break;
      case 'end':
        _finish(sendSignal: false, message: 'Собеседник завершил звонок');
        break;
    }
  }

  Future<void> _restartOffer() async {
    final pc = _peerConnection;
    if (pc == null) return;
    try {
      final offer = await pc.createOffer({'iceRestart': true});
      await pc.setLocalDescription(offer);
      _send('offer', {'data': {'sdp': offer.sdp, 'type': offer.type}, 'restart': true});
    } catch (e) {
      debugPrint('ICE restart offer failed: $e');
    }
  }

  Future<void> _handleOffer(dynamic data) async {
    if (data is! Map) return;
    try {
      if (_peerConnection == null) await _createPeerConnection();
      if (_localStream == null) await _getLocalMedia();
      await _peerConnection!.setRemoteDescription(RTCSessionDescription(data['sdp']?.toString(), data['type']?.toString()));
      await _flushIce();
      final answer = await _peerConnection!.createAnswer();
      await _peerConnection!.setLocalDescription(answer);
      _send('answer', {'data': {'sdp': answer.sdp, 'type': answer.type}});
    } catch (e) {
      if (mounted) setState(() => _status = 'Ошибка согласования: $e');
    }
  }

  Future<void> _handleAnswer(dynamic data) async {
    if (data is! Map || _peerConnection == null) return;
    try {
      await _peerConnection!.setRemoteDescription(RTCSessionDescription(data['sdp']?.toString(), data['type']?.toString()));
      await _flushIce();
    } catch (e) {
      debugPrint('Call answer error: $e');
    }
  }

  Future<void> _handleIce(dynamic data) async {
    if (data is! Map) return;
    final candidate = RTCIceCandidate(data['candidate']?.toString(), data['sdpMid']?.toString(), data['sdpMLineIndex'] is int ? data['sdpMLineIndex'] as int : int.tryParse('${data['sdpMLineIndex']}'));
    final description = await _peerConnection?.getRemoteDescription();
    if (description == null) {
      _pendingIce.add(candidate);
    } else {
      try { await _peerConnection?.addCandidate(candidate); } catch (e) { debugPrint('ICE add failed: $e'); }
    }
  }

  Future<void> _flushIce() async {
    final pending = List<RTCIceCandidate>.from(_pendingIce);
    _pendingIce.clear();
    for (final candidate in pending) {
      try { await _peerConnection?.addCandidate(candidate); } catch (e) { debugPrint('Queued ICE failed: $e'); }
    }
  }

  void _send(String action, [Map<String, dynamic> extra = const {}]) {
    _ws.sendCallSignal(
      toUserId: widget.peerId,
      action: action,
      callId: widget.callId,
      media: widget.media,
      data: extra,
    );
  }

  Future<void> _toggleMic() async {
    final tracks = _localStream?.getAudioTracks() ?? [];
    if (tracks.isEmpty) return;
    setState(() => _muted = !_muted);
    for (final track in tracks) { track.enabled = !_muted; }
  }

  Future<void> _toggleCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? [];
    if (tracks.isEmpty) return;
    setState(() => _cameraOff = !_cameraOff);
    for (final track in tracks) { track.enabled = !_cameraOff; }
  }

  Future<void> _toggleSpeaker() async {
    _speaker = !_speaker;
    await Helper.setSpeakerphoneOn(_speaker);
    if (mounted) setState(() {});
  }

  Future<void> _finish({bool sendSignal = true, String? message}) async {
    if (_ending) return;
    _ending = true;
    await CallSounds.stop();
    if (sendSignal && await _ws.ensureConnected(widget.currentUserId)) {
      _send(_accepted ? 'end' : 'reject');
    }
    try { await _peerConnection?.close(); } catch (_) {}
    try { await _peerConnection?.dispose(); } catch (_) {}
    _peerConnection = null;
    try { await _localStream?.dispose(); } catch (_) {}
    try { await _remoteStream?.dispose(); } catch (_) {}
    if (mounted) {
      if (message != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    unawaited(CallSounds.stop());
    _events?.cancel();
    if (DirectCallScreen.activeCallId == widget.callId) DirectCallScreen.activeCallId = null;
    if (!_ending) {
      _send(_accepted ? 'end' : 'reject');
      _peerConnection?.close();
      _peerConnection?.dispose();
      _localStream?.dispose();
      _remoteStream?.dispose();
    }
    _localRenderer.dispose();
    _remoteRenderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_video && _remoteStream != null)
            RTCVideoView(_remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
          else
            Center(child: CircleAvatar(radius: 62, backgroundColor: AppTheme.primary.withValues(alpha: .16), backgroundImage: widget.peerAvatar != null && widget.peerAvatar!.isNotEmpty ? NetworkImage(widget.peerAvatar!) : null, child: widget.peerAvatar == null || widget.peerAvatar!.isEmpty ? Text(widget.peerName.isNotEmpty ? widget.peerName[0].toUpperCase() : '?', style: TextStyle(color: AppTheme.primary, fontSize: 44, fontWeight: FontWeight.w800)) : null)),
          if (_video && _localStream != null && !_cameraOff)
            Positioned(right: 18, top: 62, width: 112, height: 156, child: ClipRRect(borderRadius: BorderRadius.circular(18), child: RTCVideoView(_localRenderer, mirror: true, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover))),
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .18), Colors.transparent, Colors.black.withValues(alpha: .82)])))),
          SafeArea(child: Column(children: [
            const SizedBox(height: 34),
            Text(widget.peerName, style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(_status, style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 14)),
            const Spacer(),
            if (widget.incoming && !_accepted)
              Padding(padding: const EdgeInsets.only(bottom: 26), child: Text(_video ? 'Входящий видеозвонок' : 'Входящий аудиозвонок', style: const TextStyle(color: Colors.white, fontSize: 17))),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 34),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                if (_accepted) _control(Icons.mic_off_rounded, _muted, _toggleMic, 'Микрофон'),
                if (_video && _accepted) _control(Icons.videocam_off_rounded, _cameraOff, _toggleCamera, 'Камера'),
                if (_accepted) _control(_speaker ? Icons.volume_up_rounded : Icons.hearing_rounded, !_speaker, _toggleSpeaker, 'Звук'),
                if (widget.incoming && !_accepted) _control(Icons.call_end_rounded, false, () => _finish(), 'Отклонить', color: Colors.red),
                if (widget.incoming && !_accepted) _control(Icons.call_rounded, false, _accept, 'Принять', color: Colors.green),
                if (!widget.incoming || _accepted) _control(Icons.call_end_rounded, false, () => _finish(), 'Завершить', color: Colors.red),
              ]),
            ),
          ])),
        ],
      ),
    );
  }

  Widget _control(IconData icon, bool active, VoidCallback onTap, String label, {Color? color}) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Material(color: color ?? (active ? AppTheme.primary : Colors.white.withValues(alpha: .15)), shape: const CircleBorder(), child: InkWell(onTap: onTap, customBorder: const CircleBorder(), child: SizedBox(width: 62, height: 62, child: Icon(icon, color: Colors.white, size: 27)))),
      const SizedBox(height: 8), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
    ]);
  }
}

class GroupCallScreen extends StatefulWidget {
  final String roomCode;
  final String roomName;
  final bool video;
  const GroupCallScreen({super.key, required this.roomCode, required this.roomName, this.video = false});

  @override
  State<GroupCallScreen> createState() => _GroupCallScreenState();
}

class _GroupCallScreenState extends State<GroupCallScreen> {
  dynamic _room;
  bool _loading = true;
  bool _error = false;
  bool _micEnabled = true;
  bool _cameraEnabled = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    if (mounted) setState(() { _loading = true; _error = false; });
    try {
      final api = _GroupCallApi();
      final credentials = await api.token(widget.roomCode);
      final url = credentials['url']?.toString() ?? '';
      final token = credentials['token']?.toString() ?? '';
      if (url.isEmpty || token.isEmpty) throw Exception('Сервер не вернул LiveKit token');
      final room = lk.Room();
      await room.connect(url, token);
      await room.localParticipant?.setMicrophoneEnabled(true);
      if (widget.video) await room.localParticipant?.setCameraEnabled(true);
      room.addListener(_refresh);
      if (!mounted) { await room.disconnect(); await room.dispose(); return; }
      setState(() {
        _room = room;
        _loading = false;
        _error = false;
        _cameraEnabled = widget.video;
      });
    } catch (e) {
      debugPrint('LiveKit connect error: $e');
      if (mounted) setState(() { _loading = false; _error = true; });
    }
  }

  void _refresh() { if (mounted) setState(() {}); }

  Future<void> _toggleMic() async {
    final next = !_micEnabled;
    await _room?.localParticipant?.setMicrophoneEnabled(next);
    if (mounted) setState(() => _micEnabled = next);
  }

  Future<void> _toggleCamera() async {
    final next = !_cameraEnabled;
    await _room?.localParticipant?.setCameraEnabled(next);
    if (mounted) setState(() => _cameraEnabled = next);
  }

  Future<void> _leave() async {
    final room = _room;
    if (room != null) {
      room.removeListener(_refresh);
      await room.disconnect();
      await room.dispose();
      _room = null;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    final room = _room;
    if (room != null) {
      room.removeListener(_refresh);
      room.disconnect();
      room.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final participants = _room == null ? <dynamic>[] : <dynamic>[_room.localParticipant, ..._room.remoteParticipants.values];
    return Scaffold(
      backgroundColor: const Color(0xFF090909),
      appBar: AppBar(title: Text(widget.roomName), backgroundColor: const Color(0xFF111111), foregroundColor: Colors.white, actions: [Padding(padding: const EdgeInsets.only(right: 14), child: Center(child: Text('${participants.length}', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700))))]),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : _error
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Не удалось подключиться к групповому звонку', style: TextStyle(color: Colors.white)), const SizedBox(height: 12), ElevatedButton(onPressed: _connect, child: const Text('Повторить'))]))
              : Column(children: [
                  Expanded(child: GridView.builder(padding: const EdgeInsets.all(12), gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 260, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .9), itemCount: participants.length, itemBuilder: (context, index) {
                    final participant = participants[index];
                    final pubs = participant.videoTrackPublications;
                    dynamic videoTrack;
                    for (final pub in pubs) { if (pub.track != null && !pub.muted) { videoTrack = pub.track; break; } }
                    return Container(decoration: BoxDecoration(color: const Color(0xFF171717), borderRadius: BorderRadius.circular(22), border: Border.all(color: AppTheme.glassBorder)), clipBehavior: Clip.antiAlias, child: Stack(fit: StackFit.expand, children: [
                      if (videoTrack != null) _liveKitVideo(videoTrack) else Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircleAvatar(radius: 34, backgroundColor: AppTheme.primary.withValues(alpha: .16), child: Text((participant.name.toString().isNotEmpty ? participant.name.toString()[0] : '?').toUpperCase(), style: TextStyle(color: AppTheme.primary, fontSize: 27, fontWeight: FontWeight.w800))), const SizedBox(height: 10), Text(participant.name.toString(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))])),
                      Positioned(left: 10, bottom: 10, right: 10, child: Text(participant.name.toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, shadows: [Shadow(blurRadius: 8, color: Colors.black)]))),
                    ]));
                  })),
                  Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 30), child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    _groupControl(_micEnabled ? Icons.mic_rounded : Icons.mic_off_rounded, _toggleMic, _micEnabled ? 'Микрофон' : 'Включить'),
                    _groupControl(_cameraEnabled ? Icons.videocam_rounded : Icons.videocam_off_rounded, _toggleCamera, 'Камера'),
                    _groupControl(Icons.call_end_rounded, _leave, 'Выйти', danger: true),
                  ])),
                ]),
    );
  }

  Widget _liveKitVideo(dynamic track) => lk.VideoTrackRenderer(track as lk.VideoTrack, fit: lk.VideoViewFit.cover);

  Widget _groupControl(IconData icon, VoidCallback onTap, String label, {bool danger = false}) => Column(mainAxisSize: MainAxisSize.min, children: [Material(color: danger ? Colors.red : AppTheme.primary.withValues(alpha: .18), shape: const CircleBorder(), child: InkWell(onTap: onTap, customBorder: const CircleBorder(), child: SizedBox(width: 58, height: 58, child: Icon(icon, color: danger ? Colors.white : AppTheme.primary)))), const SizedBox(height: 7), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11))]);
}

// Keep API and SDK imports isolated so the group-call screen stays focused on UI.
class _GroupCallApi {
  Future<Map<String, dynamic>> token(String code) async {
    // ApiClient is imported lazily here through the app's normal API client.
    final api = ApiClient();
    try { return await api.getLiveKitToken(code); } finally { api.dispose(); }
  }
}
