import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiriki/features/browse/item_card.dart';
import 'package:shiriki/models/category.dart';
import 'package:shiriki/models/item.dart';
import 'package:shiriki/theme.dart';

void main() {
  const item = Item(
    id: 'i1',
    ownerId: 'u1',
    ownerName: 'Amina',
    title: 'Camping tent for four',
    description: '',
    category: ItemCategory.outdoor,
    mode: ItemMode.give,
    photoUrls: [],
    geohash: 'kzf65f',
    lat: -1.04,
    lng: 37.08,
    areaName: 'Thika',
    status: ItemStatus.available,
  );

  testWidgets('ItemCard shows the title, badge and distance', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: SizedBox(width: 220, height: 320, child: ItemCard(item: item, distanceKm: 1.3, onTap: () => tapped = true)),
      ),
    ));

    expect(find.text('Camping tent for four'), findsOneWidget);
    expect(find.text('Free to take'), findsOneWidget);
    expect(find.text('1.5 km, Thika'), findsOneWidget);
    expect(find.byIcon(ItemCategory.outdoor.icon), findsOneWidget);

    await tester.tap(find.byType(ItemCard));
    expect(tapped, isTrue);
  });
}
