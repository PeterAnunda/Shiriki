import 'package:material_ui/material_ui.dart';

enum ItemCategory {
  tools('Tools', Icons.handyman_outlined),
  kitchen('Kitchen', Icons.soup_kitchen_outlined),
  books('Books', Icons.menu_book_outlined),
  baby('Baby & kids', Icons.child_friendly_outlined),
  electronics('Electronics', Icons.devices_other_outlined),
  outdoor('Garden & outdoor', Icons.yard_outlined),
  events('Events & party', Icons.celebration_outlined),
  sports('Sports', Icons.sports_soccer_outlined),
  other('Other', Icons.category_outlined);

  const ItemCategory(this.label, this.icon);
  final String label;
  final IconData icon;

  static ItemCategory fromName(String? name) =>
      ItemCategory.values.firstWhere((c) => c.name == name, orElse: () => ItemCategory.other);
}

enum ItemMode {
  lend('To lend', 'Lend it'),
  give('Free to take', 'Give it away');

  const ItemMode(this.badge, this.choice);
  final String badge;
  final String choice;

  static ItemMode fromName(String? name) =>
      ItemMode.values.firstWhere((m) => m.name == name, orElse: () => ItemMode.lend);
}

enum ItemStatus {
  available('Available'),
  paused('Paused'),
  given('Given away');

  const ItemStatus(this.label);
  final String label;

  static ItemStatus fromName(String? name) =>
      ItemStatus.values.firstWhere((s) => s.name == name, orElse: () => ItemStatus.available);
}
