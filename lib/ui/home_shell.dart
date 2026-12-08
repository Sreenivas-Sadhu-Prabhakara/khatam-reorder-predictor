import 'package:flutter/material.dart';

import 'buy_list_screen.dart';
import 'items_screen.dart';
import 'log_screen.dart';
import 'settings_screen.dart';

/// Four tabs: the list (the point of the app), the daily log that feeds it,
/// the item list, and the beat settings.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Lets a screen switch tabs, e.g. the empty buy list sending the owner to
  /// the item list.
  static void goTo(BuildContext context, int tab) =>
      context.findAncestorStateOfType<_HomeShellState>()?._select(tab);

  static const int buyTab = 0;
  static const int logTab = 1;
  static const int itemsTab = 2;
  static const int settingsTab = 3;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = HomeShell.buyTab;

  void _select(int tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [
          BuyListScreen(),
          LogScreen(),
          ItemsScreen(),
          SettingsScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Buy list',
          ),
          NavigationDestination(
            icon: Icon(Icons.edit_note_outlined),
            selectedIcon: Icon(Icons.edit_note),
            label: 'Daily log',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Items',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: 'Beat',
          ),
        ],
      ),
    );
  }
}
