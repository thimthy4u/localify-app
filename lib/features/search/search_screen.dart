import 'package:flutter/material.dart';

class SearchScreen extends StatelessWidget {
  final ValueChanged<String> onSearch;
  final List<Widget> tracks;
  const SearchScreen({super.key, required this.onSearch, required this.tracks});
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
                onChanged: onSearch,
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Songs, artists, albums',
                    border: OutlineInputBorder()))),
        Expanded(child: ListView(children: tracks))
      ]);
}
