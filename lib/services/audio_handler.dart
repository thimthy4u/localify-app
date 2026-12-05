import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';

class LocalAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  final player = AudioPlayer();

  Timer? _timer;
  DateTime? deadline;

  bool endOfTrack = false;
  int? _previousIndex;

  LocalAudioHandler() {
    // Listen for playback changes.
    player.playbackEventStream.listen((_) {
      _publishState();
    });

    // Synchronize play/pause button.
    player.playingStream.listen((_) {
      _publishState();
    });

    // Synchronize processing state.
    player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        endOfTrack = false;

        if (player.playing) {
          unawaited(pause());
        }
      }

      _publishState();
    });

    // Synchronize the current song.
    player.currentIndexStream.listen((index) {
      if (endOfTrack && _previousIndex != null && index != _previousIndex) {
        endOfTrack = false;
        unawaited(pause());
      }

      _previousIndex = index;

      if (index != null && index >= 0 && index < queue.value.length) {
        mediaItem.add(queue.value[index]);
      }

      _publishState();
    });

    // Update the song duration.
    player.durationStream.listen((duration) {
      final item = mediaItem.value;
      final index = player.currentIndex;

      if (item != null &&
          duration != null &&
          item.duration != duration &&
          index != null &&
          index >= 0 &&
          index < queue.value.length &&
          queue.value[index].id == item.id) {
        final updatedItem = item.copyWith(
          duration: duration,
        );

        final updatedQueue = List<MediaItem>.from(queue.value);

        updatedQueue[index] = updatedItem;

        queue.add(updatedQueue);
        mediaItem.add(updatedItem);
      }

      _publishState();
    });

    player.shuffleModeEnabledStream.listen((_) {
      _publishState();
    });

    player.loopModeStream.listen((_) {
      _publishState();
    });

    _publishState();
  }

  // Android media notification and media session.
  void _publishState() {
    final processingState = const {
      ProcessingState.idle: AudioProcessingState.idle,
      ProcessingState.loading: AudioProcessingState.loading,
      ProcessingState.buffering: AudioProcessingState.buffering,
      ProcessingState.ready: AudioProcessingState.ready,
      ProcessingState.completed: AudioProcessingState.completed,
    }[player.processingState]!;

    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (player.playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [
          0,
          1,
          2,
        ],
        processingState: processingState,
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: player.currentIndex,
        shuffleMode: player.shuffleModeEnabled
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        repeatMode: const {
          LoopMode.off: AudioServiceRepeatMode.none,
          LoopMode.one: AudioServiceRepeatMode.one,
          LoopMode.all: AudioServiceRepeatMode.all,
        }[player.loopMode]!,
      ),
    );

    print(
      '[LocalifyAudio] '
      'playing=${player.playing}, '
      'state=$processingState, '
      'song=${mediaItem.value?.title}',
    );
  }

  // Load a playlist and start playing.
  Future<void> load(
    List<MediaItem> items,
    int index,
  ) async {
    if (items.isEmpty || index < 0 || index >= items.length) {
      return;
    }

    await player.pause();

    endOfTrack = false;
    _previousIndex = null;

    queue.add(items);
    mediaItem.add(items[index]);

    await player.setAudioSources(
      items.map((item) {
        return AudioSource.uri(
          Uri.parse(item.extras!['uri'] as String),
          tag: item,
        );
      }).toList(),
      initialIndex: index,
      initialPosition: Duration.zero,
    );

    _publishState();

    unawaited(play());
  }

  // Play.
  @override
  Future<void> play() async {
    if (queue.value.isEmpty) return;

    if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero);
    }

    final playingFuture = player.play();

    _publishState();

    await playingFuture;
  }

  // Pause.
  @override
  Future<void> pause() async {
    await player.pause();
    _publishState();
  }

  // Seek.
  @override
  Future<void> seek(Duration position) async {
    await player.seek(position);
    _publishState();
  }

  // Next song.
  @override
  Future<void> skipToNext() async {
    if (player.hasNext) {
      await player.seekToNext();
    }

    _publishState();
  }

  // Previous song.
  @override
  Future<void> skipToPrevious() async {
    if (player.hasPrevious) {
      await player.seekToPrevious();
    } else if (queue.value.isNotEmpty) {
      await player.seek(Duration.zero);
    }

    _publishState();
  }

  // Select a song from the queue.
  @override
  Future<void> skipToQueueItem(int index) async {
    if (index >= 0 && index < queue.value.length) {
      await player.seek(
        Duration.zero,
        index: index,
      );
    }

    _publishState();
  }

  // Sleep timer.
  void setSleepTimer(int minutes) {
    _timer?.cancel();

    endOfTrack = minutes == -1;

    deadline = minutes > 0
        ? DateTime.now().add(
            Duration(minutes: minutes),
          )
        : null;

    if (minutes > 0) {
      _timer = Timer(
        Duration(minutes: minutes),
        () {
          deadline = null;
          unawaited(pause());
        },
      );
    }
  }

  // Stop playback.
  @override
  Future<void> stop() async {
    setSleepTimer(0);

    await player.stop();

    _publishState();

    await super.stop();
  }
}
