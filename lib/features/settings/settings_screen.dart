import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  final int count;
  final String timer;
  final VoidCallback onScan, onTimer;
  const SettingsScreen(
      {super.key,
      required this.count,
      required this.timer,
      required this.onScan,
      required this.onTimer});
  @override
  Widget build(BuildContext context) => ListView(children: [
        ListTile(
            leading: const Icon(Icons.sync),
            title: const Text('Rescan music library'),
            subtitle: Text('$count local tracks'),
            onTap: onScan),
        ListTile(
            leading: const Icon(Icons.timer),
            title: const Text('Sleep timer'),
            subtitle: Text(timer),
            onTap: onTimer),
        const ListTile(
            leading: Icon(Icons.wifi_off),
            title: Text('Offline mode'),
            subtitle: Text('No account or server required'))
      ]);
}
