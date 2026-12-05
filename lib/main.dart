import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'services/audio_handler.dart';
import 'shared/providers/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final handler = await AudioService.init(
    builder: LocalAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.thim.localify.audio',
      androidNotificationChannelName: 'Localify Music Playback',
      androidNotificationChannelDescription:
          'Localify background music playback controls',
      androidNotificationIcon: 'mipmap/ic_launcher',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
      androidNotificationClickStartsActivity: true,
      androidResumeOnClick: true,
      androidShowNotificationBadge: false,
      notificationColor: Color(0xff1ed760),
    ),
  );

  final session = await AudioSession.instance;

  await session.configure(
    const AudioSessionConfiguration.music(),
  );

  runApp(
    ProviderScope(
      overrides: [
        audioProvider.overrideWithValue(handler),
      ],
      child: const Localify(),
    ),
  );
}
