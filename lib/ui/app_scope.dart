import 'package:flutter/widgets.dart';

import '../data/shop_store.dart';

/// Hands the shop down the widget tree and rebuilds the screens when it
/// changes. One piece of shared state does not need a state-management
/// package.
class ShopScope extends InheritedNotifier<ShopStore> {
  const ShopScope({
    required ShopStore super.notifier,
    required super.child,
    super.key,
  });

  static ShopStore of(BuildContext context) {
    final store = context
        .dependOnInheritedWidgetOfExactType<ShopScope>()
        ?.notifier;
    assert(store != null, 'No ShopScope above this widget');
    return store!;
  }

  /// For callbacks that act but do not need to rebuild.
  static ShopStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<ShopScope>();
    assert(scope?.notifier != null, 'No ShopScope above this widget');
    return scope!.notifier!;
  }
}
