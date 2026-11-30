import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/review_ui.dart';
import '../auth/register_screen.dart';
import '../profile_screen.dart';
import 'restaurant_detail_screen.dart';

enum _Collection {
  all('All', Icons.grid_view_rounded),
  popular('Popular', Icons.local_fire_department_outlined),
  rated('Top rated', Icons.star_outline_rounded),
  recent('Recently reviewed', Icons.history);

  const _Collection(this.label, this.icon);
  final String label;
  final IconData icon;
}

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  _Collection _collection = _Collection.all;
  String? _category;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _openAccount() {
    final signedIn = context.read<AppState>().isLoggedIn;
    final route = MaterialPageRoute<void>(
      builder: (_) => signedIn ? const ProfileScreen() : const RegisterScreen(),
    );
    if (signedIn) {
      Navigator.push(context, route);
    } else {
      Navigator.pushReplacement(context, route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final query = _search.text.trim().toLowerCase();
    final categoriesByRestaurant = {
      for (final restaurant in state.restaurants)
        restaurant.id: state
            .menuItemsFor(restaurant.id)
            .map((item) => item.category)
            .where((category) =>
                category.isNotEmpty && category.toLowerCase() != 'general')
            .toSet(),
    };
    final categories = categoriesByRestaurant.values
        .expand((values) => values)
        .toSet()
        .toList()
      ..sort();
    final category = categories.contains(_category) ? _category : null;
    final matches = state.restaurants
        .where((restaurant) =>
            (category == null ||
                categoriesByRestaurant[restaurant.id]!.contains(category)) &&
            (restaurant.name.toLowerCase().contains(query) ||
                restaurant.address.toLowerCase().contains(query)))
        .toList();
    final popular = matches.where((r) => r.totalReviews > 0).toList()
      ..sort((a, b) => b.totalReviews.compareTo(a.totalReviews));
    final rated = [...popular]..sort((a, b) {
        final rating = b.averageRating.compareTo(a.averageRating);
        return rating != 0 ? rating : b.totalReviews.compareTo(a.totalReviews);
      });
    final newest = <String, DateTime>{};
    for (final restaurant in matches) {
      for (final review in state.reviewsFor(restaurant.id)) {
        final date = review.createdAt;
        if (date != null && (newest[restaurant.id]?.isBefore(date) ?? true)) {
          newest[restaurant.id] = date;
        }
      }
    }
    final recent = matches.where((r) => newest.containsKey(r.id)).toList()
      ..sort((a, b) => newest[b.id]!.compareTo(newest[a.id]!));
    final collections = {
      _Collection.all: matches,
      _Collection.popular: popular,
      _Collection.rated: rated,
      _Collection.recent: recent,
    };
    final featured = rated.take(1).toList();

    Widget section(String title, List<Restaurant> restaurants) {
      if (restaurants.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth >= 720
                  ? 3
                  : constraints.maxWidth >= 510
                      ? 2
                      : 1;
              final width =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final restaurant in restaurants)
                    SizedBox(
                        width: width,
                        child: _RestaurantCard(restaurant: restaurant)),
                ],
              );
            }),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Restaurant Review')),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (index) {
          if (index == 0) {
            _search.clear();
            _searchFocus.unfocus();
            setState(() {
              _collection = _Collection.all;
              _category = null;
            });
          } else {
            _openAccount();
          }
        },
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore),
              label: 'Explore'),
          NavigationDestination(
              icon: const Icon(Icons.person_outline),
              label: state.isLoggedIn ? 'Profile' : 'Account'),
        ],
      ),
      body: SafeArea(
        child: PageWidth(
          child: RefreshIndicator(
            onRefresh: state.loadRestaurants,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Image.asset('assets/discover-table.jpg',
                            fit: BoxFit.cover, excludeFromSemantics: true),
                      ),
                      Container(
                        padding: const EdgeInsets.all(22),
                        color: AppColors.primary.withValues(alpha: .84),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (state.currentUser case final user?)
                              Text('Welcome, ${user.name}',
                                  style:
                                      const TextStyle(color: AppColors.white)),
                            Text('Find your next table',
                                style: theme.textTheme.headlineLarge
                                    ?.copyWith(color: AppColors.white)),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _search,
                              focusNode: _searchFocus,
                              onChanged: (_) => setState(() {}),
                              textInputAction: TextInputAction.search,
                              decoration: InputDecoration(
                                labelText: 'Search by name or location',
                                floatingLabelBehavior:
                                    FloatingLabelBehavior.never,
                                prefixIcon: const Icon(Icons.search),
                                suffixIcon: _search.text.isEmpty
                                    ? null
                                    : IconButton(
                                        tooltip: 'Clear search',
                                        icon: const Icon(Icons.clear),
                                        onPressed: () {
                                          _search.clear();
                                          setState(() {});
                                        },
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (categories.isNotEmpty) ...[
                  Text('Menu categories', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, children: [
                    for (final value in categories)
                      FilterChip(
                        label: Text(value),
                        selected: category == value,
                        onSelected: (selected) =>
                            setState(() => _category = selected ? value : null),
                      ),
                  ]),
                  const SizedBox(height: 8),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final collection in _Collection.values)
                      ChoiceChip(
                        avatar: Icon(collection.icon, size: 16),
                        label: Text(collection.label),
                        selected: _collection == collection,
                        onSelected: (_) =>
                            setState(() => _collection = collection),
                      ),
                  ],
                ),
                if (state.restaurantsLoading && matches.isEmpty) ...[
                  const SizedBox(height: 24),
                  const LinearProgressIndicator(
                      semanticsLabel: 'Loading restaurants'),
                  const SizedBox(height: 14),
                  const ExcludeSemantics(
                      child: Card(child: SizedBox(height: 140))),
                ] else if (state.restaurantLoadFailed) ...[
                  const SizedBox(height: 20),
                  const Text('Could not load restaurants.'),
                  Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                          onPressed: state.loadRestaurants,
                          child: const Text('Try again'))),
                ],
                if (_collection == _Collection.recent &&
                    state.discoveryMetadataLoading)
                  const LinearProgressIndicator(
                      semanticsLabel: 'Loading recent reviews'),
                if (!state.restaurantsLoading &&
                    !state.restaurantLoadFailed &&
                    collections[_collection]!.isEmpty &&
                    !(_collection == _Collection.recent &&
                        state.discoveryMetadataLoading))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Text(query.isNotEmpty
                        ? 'No restaurants match your search.'
                        : _collection == _Collection.all
                            ? 'No restaurants available yet.'
                            : 'No restaurants in this collection yet.'),
                  ),
                if (_collection == _Collection.all &&
                    query.isEmpty &&
                    category == null) ...[
                  section('Featured · top customer rating', featured),
                  section('Popular', popular.take(3).toList()),
                  section('Highest rated', rated.take(3).toList()),
                  section('Recently reviewed', recent.take(3).toList()),
                ],
                section(
                    query.isNotEmpty
                        ? 'Search results'
                        : _collection == _Collection.all
                            ? 'All restaurants'
                            : _collection.label,
                    collections[_collection]!),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RestaurantCard extends StatelessWidget {
  const _RestaurantCard({required this.restaurant});
  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) =>
                    RestaurantDetailScreen(restaurantId: restaurant.id))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
                height: 124,
                child: RestaurantArtwork(
                    items: state.menuItemsFor(restaurant.id))),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(restaurant.name,
                      style: Theme.of(context).textTheme.titleMedium),
                  if (restaurant.address.isNotEmpty)
                    Text(restaurant.address,
                        style: const TextStyle(color: AppColors.textMuted)),
                  const SizedBox(height: 8),
                  RatingLabel(
                      rating: state.averageRatingFor(restaurant.id),
                      count: restaurant.totalReviews),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
