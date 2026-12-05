import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'core/theme/app_theme.dart';
import 'features/library/library_screen.dart';
final router=GoRouter(routes:[GoRoute(path:'/',builder:(_,__)=>const LibraryScreen())]);
class Localify extends StatelessWidget {
  const Localify({super.key});
  @override Widget build(BuildContext context)=>MaterialApp.router(debugShowCheckedModeBanner:false,title:'Localify',theme:localifyTheme(),routerConfig:router);
}
