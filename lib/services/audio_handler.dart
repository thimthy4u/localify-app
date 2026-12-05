import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
class LocalAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  final player=AudioPlayer();
  Timer? _timer;
  DateTime? deadline;
  bool endOfTrack=false;
  int? _previousIndex;
  LocalAudioHandler(){
    player.playbackEventStream.listen((event){
      playbackState.add(PlaybackState(controls:[MediaControl.skipToPrevious,player.playing?MediaControl.pause:MediaControl.play,MediaControl.skipToNext,MediaControl.stop],systemActions:const {MediaAction.seek},androidCompactActionIndices:const [0,1,2],processingState:const {ProcessingState.idle:AudioProcessingState.idle,ProcessingState.loading:AudioProcessingState.loading,ProcessingState.buffering:AudioProcessingState.buffering,ProcessingState.ready:AudioProcessingState.ready,ProcessingState.completed:AudioProcessingState.completed}[player.processingState]!,playing:player.playing,updatePosition:player.position,bufferedPosition:player.bufferedPosition,speed:player.speed,queueIndex:player.currentIndex));
      if(endOfTrack && player.processingState==ProcessingState.completed){endOfTrack=false;unawaited(pause());}
    });
    player.currentIndexStream.listen((i){if(endOfTrack && _previousIndex!=null && i!=_previousIndex){endOfTrack=false;unawaited(pause());} _previousIndex=i; if(i!=null && i>=0 && i<queue.value.length)mediaItem.add(queue.value[i]);});
  }
  Future<void> load(List<MediaItem> items,int index) async {
    await player.pause(); endOfTrack=false; _previousIndex=null; queue.add(items); mediaItem.add(items[index]);
    await player.setAudioSources(items.map((s)=>AudioSource.uri(Uri.parse(s.extras!['uri'] as String),tag:s)).toList(),initialIndex:index);
    unawaited(play());
  }
  void setSleepTimer(int minutes){_timer?.cancel();endOfTrack=minutes==-1;deadline=minutes>0?DateTime.now().add(Duration(minutes:minutes)):null;if(minutes>0){_timer=Timer(Duration(minutes:minutes),(){deadline=null;unawaited(pause());});}}
  @override Future<void> play()=>player.play();
  @override Future<void> pause()=>player.pause();
  @override Future<void> seek(Duration position)=>player.seek(position);
  @override Future<void> skipToNext()=>player.seekToNext();
  @override Future<void> skipToPrevious()=>player.seekToPrevious();
  @override Future<void> skipToQueueItem(int index)=>player.seek(Duration.zero,index:index);
  @override Future<void> stop() async {setSleepTimer(0);await player.stop();await super.stop();}
}
