
import 'package:audioplayers/audioplayers.dart';

class CallSounds {
  CallSounds._();

  static final AudioPlayer _player = AudioPlayer();

  static Future<void> incoming() async {
    await stop();
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(
      AssetSource('sounds/incoming_call.mp3'),
    );
  }

  static Future<void> outgoing() async {
    await stop();
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(
      AssetSource('sounds/outgoing_call.mp3'),
    );
  }

  static Future<void> stop() async {
    await _player.stop();
  }
}
