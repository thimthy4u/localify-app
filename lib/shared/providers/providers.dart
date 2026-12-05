import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/audio_handler.dart';
import '../../core/database/app_database.dart';
final audioProvider=Provider<LocalAudioHandler>((ref)=>throw UnimplementedError());
final databaseProvider=Provider<AppDatabase>((ref){final db=AppDatabase();ref.onDispose(()=>db.close());return db;});
