import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../models.dart';
import '../playback.dart';
import '../sources/net.dart';
import 'theme.dart';

/// The quiet little player behind the preview panes (TV guide and channel
/// list). The home screen owns one and shares it, so switching between the
/// list and the guide only swaps the stream.
///
/// The mpv player is created on first use and kept until [stop] with
/// `release`. Call [stop] before opening the full-screen player: many accounts
/// allow only one stream at a time.
class PreviewPlayer extends ChangeNotifier {
  PreviewPlayer(this.settings);

  /// Read when the player is created, so it follows Settings → Playback.
  final PlaybackSettings Function() settings;

  Player? _player;
  VideoController? _video;
  StreamSubscription? _errors;
  Timer? _timer;
  int _gen = 0;
  bool _disposed = false;

  /// Disposal of the last released player. A new player waits for it: creating
  /// one while another is being torn down can leave the new one never ready.
  static Future<void> _releasing = Future.value();

  /// Key of the item playing (or opening) in the preview.
  String? key;
  String? error;

  VideoController? get video => _video;
  bool get showingVideo => _video != null && key != null && error == null;

  /// Starts [item] once focus rests on it, so scrolling a list doesn't open a
  /// stream per row.
  void schedule(MediaItem item, {Duration delay = const Duration(milliseconds: 900)}) {
    _timer?.cancel();
    if (key == item.key) return;
    _timer = Timer(delay, () => _start(item));
  }

  Future<void> _start(MediaItem item) async {
    if (_disposed || item.sources.isEmpty) return;
    final gen = ++_gen;
    if (_player == null) {
      await _releasing;
      if (_disposed || gen != _gen) return;
      final (p, v, ready) = createPlayer(settings(), preview: true);
      _player = p;
      _video = v;
      notifyListeners();
      _errors = p.stream.error.listen((e) {
        if (e.startsWith('Failed to open') && !_disposed) {
          error = 'Preview unavailable';
          notifyListeners();
        }
      });
      await ready;
    }
    if (_disposed || gen != _gen || _player == null) return;
    key = item.key;
    error = null;
    notifyListeners();
    await _player!.open(Media(item.sources.first, httpHeaders: const {'User-Agent': userAgent}));
  }

  /// Stops the stream. With [release] the player itself is freed too (when
  /// the pane closes).
  Future<void> stop({bool release = false}) async {
    _timer?.cancel();
    _gen++;
    final hadKey = key != null;
    key = null;
    final p = _player;
    if (p != null) {
      if (release) {
        await _errors?.cancel();
        _errors = null;
        _player = null;
        _video = null;
        await (_releasing = _releasing.then((_) => p.dispose()));
      } else {
        await p.stop();
      }
    }
    if (hadKey && !_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stop(release: true);
    super.dispose();
  }
}

/// The 16:9 video box of a preview pane, with a message while nothing plays.
class PreviewVideo extends StatelessWidget {
  const PreviewVideo({super.key, required this.preview, required this.placeholder});
  final PreviewPlayer preview;

  /// Shown while the stream opens or when nothing is selected.
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(
          color: Colors.black,
          child: ListenableBuilder(
            listenable: preview,
            // The Video widget goes in as soon as the player exists, as on the
            // full-screen player: on Linux the controller only becomes ready
            // once its texture view is on screen.
            builder: (context, _) => Stack(
              fit: StackFit.expand,
              children: [
                if (preview.video != null)
                  Video(controller: preview.video!, controls: NoVideoControls, fill: Colors.black),
                if (!preview.showingVideo)
                  ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: Text(preview.error ?? placeholder, style: const TextStyle(color: muted)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
