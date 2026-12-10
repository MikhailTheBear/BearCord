
import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../../../config/app_theme.dart';
import '../../../../core/services/app_haptics.dart';

class AudioMessagePlayer extends StatefulWidget {
  final String url;
  final String fileName;

  const AudioMessagePlayer({
    super.key,
    required this.url,
    required this.fileName,
  });

  @override
  State<AudioMessagePlayer> createState() =>
      _AudioMessagePlayerState();
}

class _AudioMessagePlayerState extends State<AudioMessagePlayer> {
  // Один общий плеер на все аудиосообщения.
  // Поэтому одновременно воспроизводится только один файл.
  static final AudioPlayer _player = AudioPlayer();

  static final ValueNotifier<String?> _activeUrl =
  ValueNotifier<String?>(null);

  StreamSubscription? _positionSubscription;
  StreamSubscription? _durationSubscription;
  StreamSubscription? _stateSubscription;
  StreamSubscription? _completeSubscription;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  PlayerState _playerState = PlayerState.stopped;

  bool _loading = false;
  String? _error;

  bool get _isActive => _activeUrl.value == widget.url;

  bool get _isPlaying =>
      _isActive && _playerState == PlayerState.playing;

  @override
  void initState() {
    super.initState();

    _activeUrl.addListener(_onActiveChanged);

    _positionSubscription =
        _player.onPositionChanged.listen((position) {
          if (!mounted || !_isActive) return;

          setState(() {
            _position = position;
          });
        });

    _durationSubscription =
        _player.onDurationChanged.listen((duration) {
          if (!mounted || !_isActive) return;

          setState(() {
            _duration = duration;
          });
        });

    _stateSubscription =
        _player.onPlayerStateChanged.listen((state) {
          if (!mounted) return;

          setState(() {
            if (_isActive) {
              _playerState = state;
            } else {
              _playerState = PlayerState.stopped;
              _position = Duration.zero;
              _duration = Duration.zero;
            }
          });
        });

    _completeSubscription =
        _player.onPlayerComplete.listen((_) {
          if (!mounted || !_isActive) return;

          setState(() {
            _position = _duration;
            _playerState = PlayerState.completed;
          });
        });
  }

  void _onActiveChanged() {
    if (!mounted) return;

    setState(() {
      if (!_isActive) {
        _position = Duration.zero;
        _duration = Duration.zero;
        _playerState = PlayerState.stopped;
        _loading = false;
        _error = null;
      }
    });
  }

  Future<void> _togglePlayback() async {
    if (widget.url.isEmpty) return;

    AppHaptics.selection();

    if (_isActive) {
      if (_playerState == PlayerState.playing) {
        await _player.pause();
        return;
      }

      if (_playerState == PlayerState.paused) {
        await _player.resume();
        return;
      }
    }

    await _playNew();
  }

  Future<void> _playNew() async {
    if (!mounted) return;

    setState(() {
      _loading = true;
      _error = null;
      _position = Duration.zero;
      _duration = Duration.zero;
    });

    _activeUrl.value = widget.url;

    try {
      await _player.stop();

      await _player.setSourceUrl(widget.url);

      if (!mounted || !_isActive) return;

      await _player.resume();

      if (!mounted) return;

      setState(() {
        _loading = false;
      });
    } catch (e) {
      debugPrint('AUDIO PLAYER ERROR: $e');

      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Не удалось воспроизвести аудио';
      });
    }
  }

  Future<void> _seek(double value) async {
    final position = Duration(
      milliseconds: value.toInt(),
    );

    await _player.seek(position);

    AppHaptics.tick();
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;

    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _activeUrl.removeListener(_onActiveChanged);

    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _stateSubscription?.cancel();
    _completeSubscription?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _isActive;

    final position = active ? _position : Duration.zero;
    final duration = active ? _duration : Duration.zero;

    final maxValue = duration.inMilliseconds.toDouble();

    final currentValue = position.inMilliseconds
        .toDouble()
        .clamp(0.0, maxValue > 0 ? maxValue : 1.0);

    return Container(
      constraints: const BoxConstraints(
        minWidth: 240,
        maxWidth: 340,
      ),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppTheme.divider,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.music_note_rounded,
                  color: AppTheme.primary,
                  size: 24,
                ),
              ),

              const SizedBox(width: 11),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.fileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      _error ??
                          (active && _loading
                              ? 'Загрузка...'
                              : 'Аудиосообщение'),
                      style: TextStyle(
                        color: _error != null
                            ? AppTheme.error
                            : AppTheme.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              IconButton(
                onPressed: _loading ? null : _togglePlayback,
                style: IconButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.black,
                  fixedSize: const Size(44, 44),
                ),
                icon: _loading
                    ? const SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black,
                  ),
                )
                    : Icon(
                  _isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  size: 27,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 5,
              ),
              overlayShape: const RoundSliderOverlayShape(
                overlayRadius: 12,
              ),
              activeTrackColor: AppTheme.primary,
              inactiveTrackColor: AppTheme.divider,
              thumbColor: AppTheme.primary,
            ),
            child: Slider(
              value: currentValue,
              min: 0,
              max: maxValue > 0 ? maxValue : 1,
              onChanged: active && maxValue > 0 && !_loading
                  ? _seek
                  : null,
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(position),
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10,
                  ),
                ),

                Text(
                  _formatDuration(duration),
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
