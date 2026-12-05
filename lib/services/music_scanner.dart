import 'package:drift/drift.dart';
import 'package:on_audio_query/on_audio_query.dart';

import '../core/database/app_database.dart';

class MusicScanner {
  final query = OnAudioQuery();

  Future<List<SongModel>> scan(AppDatabase db) async {
    // Request music storage permission.
    if (!await query.permissionsStatus() && !await query.permissionsRequest()) {
      throw StateError(
        'Allow music access in Android settings.',
      );
    }

    // Scan music from local storage.
    final songs = (await query.querySongs(
      sortType: SongSortType.TITLE,
      uriType: UriType.EXTERNAL,
    ))
        .where((s) => s.uri != null && (s.isMusic ?? true))
        .toList();

    // Synchronize local music with Drift SQLite.
    await db.sync(
      songs
          .map(
            (s) => TracksCompanion.insert(
              id: Value(s.id),
              uri: s.uri!,
              title: s.title,
              artist: s.artist ?? 'Unknown artist',
              album: s.album ?? 'Unknown album',
              duration: s.duration ?? 0,
            ),
          )
          .toList(),
    );

    return songs;
  }
}
