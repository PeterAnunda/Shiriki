import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/geo.dart';
import '../../models/category.dart';
import '../../models/item.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import 'item_card.dart';

class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  double _radiusKm = 5;
  ItemCategory? _category;
  String _query = '';

  List<NearbyItem> _filter(List<NearbyItem> items) {
    final q = _query.trim().toLowerCase();
    return items.where((n) {
      if (_category != null && n.item.category != _category) return false;
      if (q.isEmpty) return true;
      return n.item.title.toLowerCase().contains(q) || n.item.description.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _refresh() async {
    ref.invalidate(nearbyItemsProvider(_radiusKm));
    await ref.read(nearbyItemsProvider(_radiusKm).future);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(myProfileProvider).value;
    final nearby = ref.watch(nearbyItemsProvider(_radiusKm));

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/items/new'),
        icon: const Icon(Icons.add),
        label: const Text('Post an item'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Near ${profile?.areaName ?? 'you'}',
                          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Search, e.g. ladder, tent, blender',
                        ),
                        textInputAction: TextInputAction.search,
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(child: _chips(theme)),
              ...nearby.when<List<Widget>>(
                loading: () => [
                  const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator())),
                ],
                error: (e, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorView(message: friendlyError(e), onRetry: _refresh),
                  ),
                ],
                data: (items) {
                  final shown = _filter(items);
                  if (shown.isEmpty) {
                    return [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyState(
                          icon: Icons.travel_explore,
                          title: items.isEmpty
                              ? 'Nothing shared within ${_radiusKm.round()} km yet'
                              : 'No matches',
                          message: items.isEmpty
                              ? 'Try a wider distance, or post something of your own to get things going.'
                              : 'Try another search or category.',
                        ),
                      ),
                    ];
                  }
                  return [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 240,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          childAspectRatio: 0.72,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, i) {
                            final n = shown[i];
                            return ItemCard(
                              item: n.item,
                              distanceKm: n.distanceKm,
                              onTap: () => context.push('/items/${n.item.id}'),
                            );
                          },
                          childCount: shown.length,
                        ),
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chips(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final r in radiusChoicesKm)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('Within ${formatDistance(r)}'),
                    selected: _radiusKm == r,
                    onSelected: (_) => setState(() => _radiusKm = r),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: const Text('All'),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
              ),
              for (final c in ItemCategory.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(c.icon, size: 18),
                    label: Text(c.label),
                    selected: _category == c,
                    onSelected: (_) => setState(() => _category = _category == c ? null : c),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
