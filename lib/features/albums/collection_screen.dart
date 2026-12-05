import 'package:flutter/material.dart';
class CollectionScreen extends StatelessWidget {
  final String title;final Map<String,VoidCallback> groups;
  const CollectionScreen({super.key,required this.title,required this.groups});
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(title)),body:ListView(children:groups.entries.map((e)=>ListTile(leading:const Icon(Icons.album),title:Text(e.key),onTap:e.value)).toList()));
}
