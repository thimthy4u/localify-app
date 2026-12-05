import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
part 'app_database.g.dart';

class Tracks extends Table {
  IntColumn get id => integer()();
  TextColumn get uri => text()();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  TextColumn get album => text()();
  IntColumn get duration => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

class UserState extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Tracks, UserState])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(driftDatabase(name: 'localify'));
  @override
  int get schemaVersion => 1;
  Future<String?> read(String key) async =>
      (await (select(userState)..where((t) => t.key.equals(key)))
              .getSingleOrNull())
          ?.value;
  Future<void> write(String key, String value) async {
    await into(userState).insertOnConflictUpdate(
        UserStateCompanion.insert(key: key, value: value));
  }

  Future<void> sync(List<TracksCompanion> rows) async {
    await transaction(() async {
      await delete(tracks).go();
      await batch((b) => b.insertAll(tracks, rows));
    });
  }
}
