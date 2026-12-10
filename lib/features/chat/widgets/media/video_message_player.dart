
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../../config/app_theme.dart';
import '../../../../core/services/app_haptics.dart';

class VideoMessagePlayer extends StatefulWidget {
  final String url;
  final String fileName;

  const VideoMessagePlayer({
    super.key,
    required this.url,
    required this.fileName,
  });

  @override
  State<VideoMessagePlayer> createState() =>
      _VideoMessagePlayerState();
}

class _VideoMessagePlayerState extends State<VideoMessagePlayer> {
  late final VideoPlayerController _controller;

  bool _initialized = false;

  @override
  void initState() {
    super.initState();

    _controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.url),
    );

    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.initialize();
      await _controller.setLooping(false);

      if (!mounted) return;

      setState(() {
        _initialized = true;
      });
    } catch (e) {
      debugPrint('VIDEO PLAYER ERROR: $e');

      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _togglePlayback() async {
    AppHaptics.selection();

    if (_controller.value.isPlaying) {
      await _controller.pause();
    } else {
      if (_controller.value.position >=
          _controller.value.duration) {
        await _controller.seekTo(Duration.zero);
      }

      await _controller.play();
    }
  }

  Future<void> _openFullscreen() async {
    AppHaptics.selection();

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FullscreenVideoPage(
          controller: _controller,
          fileName: widget.fileName,
        ),
      ),
    );

    if (mounted) {
      setState(() {});
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;

    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 320,
      constraints: const BoxConstraints(maxWidth: 340),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppTheme.divider,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: _initialized
                ? _controller.value.aspectRatio
                : 16 / 9,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  color: AppTheme.background,
                  width: double.infinity,
                  child: _initialized
                      ? VideoPlayer(_controller)
                      : const SizedBox.expand(),
                ),

                if (!_initialized &&
                    !_controller.value.hasError)
                  CircularProgressIndicator(
                    color: AppTheme.primary,
                  ),

                if (_controller.value.hasError)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: AppTheme.error,
                        size: 38,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Не удалось загрузить видео',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),

                if (_initialized)
                  ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: _controller,
                    builder: (context, value, child) {
                      return Stack(
                        children: [
                          Center(
                            child: AnimatedOpacity(
                              opacity: value.isPlaying ? 0 : 1,
                              duration: const Duration(
                                milliseconds: 180,
                              ),
                              child: IconButton(
                                onPressed: _togglePlayback,
                                icon: Icon(
                                  Icons.play_circle_fill_rounded,
                                  size: 58,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                          ),

                          if (value.isPlaying)
                            Positioned.fill(
                              child: GestureDetector(
                                onTap: _togglePlayback,
                                behavior:
                                HitTestBehavior.translucent,
                              ),
                            ),

                          Positioned(
                            left: 8,
                            right: 8,
                            bottom: 8,
                            child: Row(
                              children: [
                                Text(
                                  _formatDuration(value.position),
                                  style: TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 10,
                                  ),
                                ),

                                const SizedBox(width: 7),

                                Expanded(
                                  child: VideoProgressIndicator(
                                    _controller,
                                    allowScrubbing: true,
                                    colors: VideoProgressColors(
                                      playedColor: AppTheme.primary,
                                      bufferedColor:
                                      AppTheme.textMuted.withOpacity(0.35),
                                      backgroundColor:
                                      AppTheme.divider,
                                    ),
                                    padding:
                                    const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                  ),
                                ),

                                const SizedBox(width: 7),

                                Text(
                                  _formatDuration(value.duration),
                                  style: TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 10,
                                  ),
                                ),

                                const SizedBox(width: 5),

                                InkWell(
                                  onTap: _openFullscreen,
                                  child: Icon(
                                    Icons.fullscreen_rounded,
                                    color: AppTheme.textPrimary,
                                    size: 23,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(11),
            child: Row(
              children: [
                Icon(
                  Icons.movie_rounded,
                  color: AppTheme.primary,
                  size: 21,
                ),

                const SizedBox(width: 9),

                Expanded(
                  child: Text(
                    widget.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

                if (_initialized)
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppTheme.success,
                    size: 16,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// FULLSCREEN VIDEO
// ============================================================

class _FullscreenVideoPage extends StatelessWidget {
  final VideoPlayerController controller;
  final String fileName;

  const _FullscreenVideoPage({
    required this.controller,
    required this.fileName,
  });

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;

    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.textPrimary,
        elevation: 0,
        title: Text(
          fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
      body: Center(
        child: ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: controller,
          builder: (context, value, child) {
            return AspectRatio(
              aspectRatio: value.aspectRatio > 0
                  ? value.aspectRatio
                  : 16 / 9,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  VideoPlayer(controller),

                  IconButton(
                    onPressed: () async {
                      AppHaptics.selection();

                      if (value.isPlaying) {
                        await controller.pause();
                      } else {
                        if (value.position >= value.duration) {
                          await controller.seekTo(Duration.zero);
                        }

                        await controller.play();
                      }
                    },
                    icon: Icon(
                      value.isPlaying
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      color: AppTheme.primary,
                      size: 64,
                    ),
                  ),

                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 8,
                    child: Row(
                      children: [
                        Text(
                          _formatDuration(value.position),
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 11,
                          ),
                        ),

                        const SizedBox(width: 8),

                        Expanded(
                          child: VideoProgressIndicator(
                            controller,
                            allowScrubbing: true,
                            colors: VideoProgressColors(
                              playedColor: AppTheme.primary,
                              bufferedColor:
                              AppTheme.textMuted.withOpacity(0.35),
                              backgroundColor: AppTheme.divider,
                            ),
                          ),
                        ),

                        const SizedBox(width: 8),

                        Text(
                          _formatDuration(value.duration),
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
