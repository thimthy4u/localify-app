import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'services/audio_handler.dart';
import 'shared/providers/providers.dart';
import 'app.dart';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final handler=await AudioService.init(builder:LocalAudioHandler.new,config:const AudioServiceConfig(androidNotificationChannelId:'com.thim.localify.audio',androidNotificationChannelName:'Music playback',androidNotificationOngoing:true));
  final session=await AudioSession.instance;
  await session.configure(const AudioSessionConfiguration.music());
  runApp(ProviderScope(overrides:[audioProvider.overrideWithValue(handler)],child:const Localify()));
}
