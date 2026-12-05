import '../home/home_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import '../albums/collection_screen.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:on_audio_query/on_audio_query.dart';
import '../../services/audio_handler.dart';
import '../../services/music_scanner.dart';
import '../../core/database/app_database.dart';
import '../../shared/providers/providers.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});
  @override
  ConsumerState<LibraryScreen> createState() => LibraryScreenState();
}

class LibraryScreenState extends ConsumerState<LibraryScreen> {
  final scanner = MusicScanner();
  LocalAudioHandler get handler => ref.read(audioProvider);
  AudioPlayer get player => handler.player;
  AppDatabase get db => ref.read(databaseProvider);
  final green = const Color(0xff1ed760);
  List<SongModel> songs = [], queue = [];
  List<int> history = [];
  Set<int> likes = {};
  Map<String, List<int>> playlists = {};

  int tab = 0;
  String search = '', message = '';
  bool loading = true;
  Timer? timer;

  StreamSubscription<int?>? indexSub;
  StreamSubscription<PlayerState>? stateSub;
  int? previousIndex;
  SongModel? get current {
    final i = player.currentIndex;
    return i != null && i >= 0 && i < queue.length ? queue[i] : null;
  }

  @override
  void initState() {
    super.initState();
    init();
    indexSub = player.currentIndexStream.listen((i) {
      previousIndex = i;
      if (mounted) setState(() {});
    });
    stateSub = player.playerStateStream.listen((s) {
      if (mounted) setState(() {});
    });
  }

  Future<void> init() async {
    try {
      history = List<int>.from(jsonDecode(await db.read('history') ?? '[]'));
      likes =
          List<int>.from(jsonDecode(await db.read('likes') ?? '[]')).toSet();
      final raw = jsonDecode(await db.read('playlists') ?? '{}') as Map;
      playlists = raw.map((k, v) => MapEntry(k.toString(), List<int>.from(v)));
      await scan();
    } catch (e) {
      if (mounted)
        setState(() {
          loading = false;
          message = '$e';
        });
    }
  }

  Future<void> save() async {
    await db.write('likes', jsonEncode(likes.toList()));
    await db.write('playlists', jsonEncode(playlists));
  }

  Future<void> scan() async {
    if (!mounted) return;
    setState(() {
      loading = true;
      message = '';
    });
    try {
      songs = await scanner.scan(db);
      if (songs.isEmpty)
        message = 'No music found. Copy MP3 files into Music and rescan.';
    } catch (e) {
      message = '$e';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String artist(SongModel s) => s.artist == null || s.artist == '<unknown>'
      ? 'Unknown artist'
      : s.artist!;
  String fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  Future<void> playSong(SongModel song, List<SongModel> list) async {
    try {
      queue = List.of(list);
      history.remove(song.id);
      history.insert(0, song.id);
      await db.write('history', jsonEncode(history.take(100).toList()));
      await handler.load(
          queue
              .map((s) => MediaItem(
                  id: '${s.id}',
                  title: s.title,
                  artist: artist(s),
                  album: s.album,
                  duration: Duration(milliseconds: s.duration ?? 0),
                  extras: {'uri': s.uri!}))
              .toList(),
          queue.indexWhere((s) => s.id == song.id));
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Playback failed: $e')));
    }
  }

  void toggleLike(SongModel s) {
    setState(() => likes.contains(s.id) ? likes.remove(s.id) : likes.add(s.id));
    unawaited(save());
  }

  Widget art(SongModel s, {double size = 50}) => QueryArtworkWidget(
      id: s.id,
      type: ArtworkType.AUDIO,
      artworkWidth: size,
      artworkHeight: size,
      artworkBorder: BorderRadius.circular(8),
      nullArtworkWidget: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
              color: const Color(0xff303030),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(Icons.music_note, size: size * .45)));
  Future<void> createPlaylist() async {
    String name = '';
    final result = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('New playlist'),
                content: TextField(
                    autofocus: true,
                    onChanged: (v) => name = v,
                    decoration:
                        const InputDecoration(hintText: 'Playlist name')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, name.trim()),
                      child: const Text('Create'))
                ]));
    if (result != null && result.isNotEmpty && mounted) {
      setState(() => playlists.putIfAbsent(result, () => []));
      await save();
    }
  }

  Future<void> addToPlaylist(SongModel song) async {
    if (playlists.isEmpty) await createPlaylist();
    if (!mounted || playlists.isEmpty) return;
    final name = await showModalBottomSheet<String>(
        context: context,
        builder: (ctx) => SafeArea(
            child: ListView(
                shrinkWrap: true,
                children: playlists.keys
                    .map((n) => ListTile(
                        leading: const Icon(Icons.playlist_add),
                        title: Text(n),
                        onTap: () => Navigator.pop(ctx, n)))
                    .toList())));
    if (name != null && mounted) {
      setState(() {
        if (!playlists[name]!.contains(song.id)) playlists[name]!.add(song.id);
      });
      await save();
    }
  }

  Widget track(SongModel s, List<SongModel> list, {String? playlist}) =>
      ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
          leading: art(s),
          title: Text(s.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: current?.id == s.id ? green : null)),
          subtitle: Text(artist(s), maxLines: 1),
          onTap: () => playSong(s, list),
          trailing: PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'like') toggleLike(s);
                if (v == 'add') addToPlaylist(s);
                if (v == 'remove') {
                  setState(() => playlists[playlist]?.remove(s.id));
                  unawaited(save());
                }
              },
              itemBuilder: (_) => [
                    PopupMenuItem(
                        value: 'like',
                        child: Text(
                            likes.contains(s.id) ? 'Unlike' : 'Like song')),
                    const PopupMenuItem(
                        value: 'add', child: Text('Add to playlist')),
                    if (playlist != null)
                      const PopupMenuItem(
                          value: 'remove', child: Text('Remove from playlist'))
                  ]));
  void openCollection(String name, List<SongModel> list, {String? playlist}) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Scaffold(
                appBar: AppBar(title: Text(name)),
                body: ListView(children: [
                  if (list.isNotEmpty)
                    ListTile(
                        leading: Icon(Icons.play_circle_fill,
                            color: green, size: 42),
                        title: const Text('Play all'),
                        onTap: () => playSong(list.first, list)),
                  ...list.map((s) => track(s, list, playlist: playlist))
                ]))));
  }

  void setTimer(int minutes) {
    handler.setSleepTimer(minutes);
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted) setState(() {});
      if (handler.deadline == null) t.cancel();
    });
    setState(() {});
  }

  Future<void> timerSheet() async {
    final value = await showModalBottomSheet<int>(
        context: context,
        builder: (ctx) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              const ListTile(
                  title: Text('Sleep timer',
                      style: TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold))),
              for (final n in [5, 10, 15, 30, 45, 60, 120])
                ListTile(
                    title: Text('$n minutes'),
                    onTap: () => Navigator.pop(ctx, n)),
              ListTile(
                  title: const Text('End of track'),
                  onTap: () => Navigator.pop(ctx, -1)),
              ListTile(
                  title: const Text('Turn off'),
                  onTap: () => Navigator.pop(ctx, 0))
            ])));
    if (value != null && mounted) setTimer(value);
  }

  String get timerText => handler.endOfTrack
      ? 'End of track'
      : handler.deadline == null
          ? 'Off'
          : fmt(handler.deadline!.difference(DateTime.now()).isNegative
              ? Duration.zero
              : handler.deadline!.difference(DateTime.now()));
  Widget controls() =>
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        IconButton(
            onPressed: () async {
              await player.setShuffleModeEnabled(!player.shuffleModeEnabled);
              setState(() {});
            },
            icon: Icon(Icons.shuffle,
                color: player.shuffleModeEnabled ? green : null)),
        IconButton(
            onPressed: player.hasPrevious ? player.seekToPrevious : null,
            icon: const Icon(Icons.skip_previous, size: 36)),
        IconButton(
            onPressed: () => player.playing ? player.pause() : player.play(),
            icon: Icon(
                player.playing
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_filled,
                size: 64,
                color: green)),
        IconButton(
            onPressed: player.hasNext ? player.seekToNext : null,
            icon: const Icon(Icons.skip_next, size: 36)),
        IconButton(
            onPressed: () async {
              await player.setLoopMode(LoopMode.values[
                  (player.loopMode.index + 1) % LoopMode.values.length]);
              setState(() {});
            },
            icon: Icon(
                player.loopMode == LoopMode.one
                    ? Icons.repeat_one
                    : Icons.repeat,
                color: player.loopMode != LoopMode.off ? green : null))
      ]);
  void nowPlaying() {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
            child: StreamBuilder<Duration>(
                stream: player.positionStream,
                builder: (_, snapshot) {
                  final s = current;
                  if (s == null) return const SizedBox();
                  final duration = player.duration ??
                      Duration(milliseconds: s.duration ?? 0);
                  final max = duration.inMilliseconds
                      .toDouble()
                      .clamp(1.0, double.infinity)
                      .toDouble();
                  final pos = (snapshot.data ?? Duration.zero);
                  return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Text('NOW PLAYING'),
                        const SizedBox(height: 24),
                        art(s, size: 260),
                        const SizedBox(height: 20),
                        Text(s.title,
                            style: const TextStyle(
                                fontSize: 24, fontWeight: FontWeight.bold)),
                        Text(artist(s)),
                        Slider(
                            value: pos.inMilliseconds
                                .toDouble()
                                .clamp(0.0, max)
                                .toDouble(),
                            max: max,
                            onChanged: (v) =>
                                player.seek(Duration(milliseconds: v.round()))),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [Text(fmt(pos)), Text(fmt(duration))]),
                        controls(),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              IconButton(
                                  onPressed: () => toggleLike(s),
                                  icon: Icon(likes.contains(s.id)
                                      ? Icons.favorite
                                      : Icons.favorite_border)),
                              IconButton(
                                  onPressed: () => addToPlaylist(s),
                                  icon: const Icon(Icons.playlist_add)),
                              TextButton.icon(
                                  onPressed: timerSheet,
                                  icon: const Icon(Icons.timer_outlined),
                                  label: Text(timerText))
                            ])
                      ]));
                })));
  }

  void groups(bool albums) {
    final grouped = <String, List<SongModel>>{};
    for (final s in songs) {
      grouped
          .putIfAbsent(
              albums ? (s.album ?? 'Unknown album') : artist(s), () => [])
          .add(s);
    }
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => CollectionScreen(
                title: albums ? 'Albums' : 'Artists',
                groups: grouped
                    .map((k, v) => MapEntry(k, () => openCollection(k, v))))));
  }

  @override
  Widget build(BuildContext context) {
    final filtered = songs
        .where((s) => '${s.title} ${artist(s)} ${s.album}'
            .toLowerCase()
            .contains(search.toLowerCase()))
        .toList();
    final s = current;
    return Scaffold(
        appBar: AppBar(
            title: Text(['Localify', 'Search', 'Your library', 'Settings'][tab],
                style: const TextStyle(fontWeight: FontWeight.bold)),
            actions: [
              IconButton(
                  onPressed: timerSheet,
                  icon: Icon(Icons.timer_outlined,
                      color: timerText != 'Off' ? green : null))
            ]),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : switch (tab) {
                0 => HomeScreen(
                    count: songs.length,
                    message: message,
                    onLiked: () => openCollection('Liked songs',
                        songs.where((s) => likes.contains(s.id)).toList()),
                    onAlbums: () => groups(true),
                    onArtists: () => groups(false),
                    onRecent: () => openCollection(
                        'Recently played',
                        history
                            .expand((id) => songs.where((s) => s.id == id))
                            .toList()),
                    tracks: songs.map((s) => track(s, songs)).toList()),
                1 => SearchScreen(
                    onSearch: (v) => setState(() => search = v),
                    tracks: filtered.map((s) => track(s, filtered)).toList()),
                2 => ListView(children: [
                    ListTile(
                        leading: Icon(Icons.favorite, color: green),
                        title: const Text('Liked songs'),
                        subtitle: Text('${likes.length} songs'),
                        onTap: () => openCollection('Liked songs',
                            songs.where((s) => likes.contains(s.id)).toList())),
                    ListTile(
                        leading: const Icon(Icons.add),
                        title: const Text('Create playlist'),
                        onTap: createPlaylist),
                    ...playlists.entries.map((e) => ListTile(
                        leading: const Icon(Icons.queue_music),
                        title: Text(e.key),
                        subtitle: Text('${e.value.length} songs'),
                        onTap: () => openCollection(
                            e.key,
                            e.value
                                .expand((id) => songs.where((s) => s.id == id))
                                .toList(),
                            playlist: e.key),
                        trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () async {
                              final yes = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                          title: Text('Delete ${e.key}?'),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, false),
                                                child: const Text('Cancel')),
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                child: const Text('Delete'))
                                          ]));
                              if (yes == true && mounted) {
                                setState(() => playlists.remove(e.key));
                                await save();
                              }
                            })))
                  ]),
                _ => SettingsScreen(
                    count: songs.length,
                    timer: timerText,
                    onScan: scan,
                    onTimer: timerSheet)
              },
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          if (s != null)
            Material(
                color: const Color(0xff253b30),
                child: ListTile(
                    onTap: nowPlaying,
                    leading: art(s),
                    title: Text(s.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(artist(s)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                          onPressed: () => toggleLike(s),
                          icon: Icon(likes.contains(s.id)
                              ? Icons.favorite
                              : Icons.favorite_border)),
                      IconButton(
                          onPressed: () =>
                              player.playing ? player.pause() : player.play(),
                          icon: Icon(
                              player.playing ? Icons.pause : Icons.play_arrow))
                    ]))),
          NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined), label: 'Home'),
                NavigationDestination(
                    icon: Icon(Icons.search), label: 'Search'),
                NavigationDestination(
                    icon: Icon(Icons.library_music_outlined), label: 'Library'),
                NavigationDestination(
                    icon: Icon(Icons.settings_outlined), label: 'Settings')
              ])
        ]));
  }

  @override
  void dispose() {
    timer?.cancel();
    indexSub?.cancel();
    stateSub?.cancel();
    super.dispose();
  }
}
