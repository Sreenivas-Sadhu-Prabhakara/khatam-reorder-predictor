import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/shop_repository.dart';
import 'data/shop_store.dart';
import 'ui/app_scope.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the device will not hand over storage the app still opens and still
  // works out the list; the store reports that it cannot keep anything.
  ShopRepository repository;
  try {
    repository = ShopRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = ShopRepository.unavailable();
  }
  runApp(KhatamApp(store: ShopStore(repository)));
}

class KhatamApp extends StatefulWidget {
  const KhatamApp({required this.store, super.key});

  final ShopStore store;

  @override
  State<KhatamApp> createState() => _KhatamAppState();
}

class _KhatamAppState extends State<KhatamApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ShopScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'Khatam',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const HomeShell(),
      ),
    );
  }
}
