import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/app_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/image_helper.dart';
import '../../widgets/review_analytics.dart';
import '../../widgets/review_ui.dart';

enum _ReviewOrder { newest, highest, lowest }

class RestaurantDetailScreen extends StatefulWidget {
  final String restaurantId;
  const RestaurantDetailScreen({super.key, required this.restaurantId});

  @override
  State<RestaurantDetailScreen> createState() => _RestaurantDetailScreenState();
}

class _RestaurantDetailScreenState extends State<RestaurantDetailScreen> {
  String? _sentiment;
  _ReviewOrder _order = _ReviewOrder.newest;

  Future<void> _composeReview() async {
    final state = context.read<AppState>();
    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReviewComposer(
        submit: (stars, text) => state.addReview(
            restaurantId: widget.restaurantId, stars: stars, text: text),
      ),
    );
    if (!mounted || submitted != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your review has been published.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final matches = state.restaurants.where((r) => r.id == widget.restaurantId);
    if (matches.isEmpty) {
      return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('This restaurant is unavailable.')));
    }
    final restaurant = matches.first;
    final reviews = state.reviewsFor(restaurant.id);
    final menu = state.menuItemsFor(restaurant.id);
    final visible = reviews
        .where((r) => _sentiment == null || r.sentiment == _sentiment)
        .toList()
      ..sort((a, b) {
        final stars = switch (_order) {
          _ReviewOrder.highest => b.stars.compareTo(a.stars),
          _ReviewOrder.lowest => a.stars.compareTo(b.stars),
          _ReviewOrder.newest => 0,
        };
        if (stars != 0) return stars;
        final aDate = a.createdAt;
        final bDate = b.createdAt;
        if (aDate == null) {
          return bDate == null
              ? reviews.indexOf(a).compareTo(reviews.indexOf(b))
              : 1;
        }
        return bDate == null ? -1 : bDate.compareTo(aDate);
      });

    Widget status(
        {required bool failed, required String label, required bool empty}) {
      if (failed) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Could not load $label.'),
              TextButton(
                onPressed: () => state.loadRestaurantDetails(restaurant.id),
                child: const Text('Try again'),
              ),
            ],
          ),
        );
      }
      if (empty &&
          (state.detailsLoading(restaurant.id) ||
              state.discoveryMetadataLoading)) {
        return LinearProgressIndicator(semanticsLabel: 'Loading $label');
      }
      return const SizedBox.shrink();
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(title: Text(restaurant.name)),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 6, 16, 12),
          child: PageWidth(
              child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _composeReview,
              icon: const Icon(Icons.rate_review_outlined),
              label: const Text('Write a review'),
            ),
          )),
        ),
        body: PageWidth(
          child: NestedScrollView(
            headerSliverBuilder: (_, __) => [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: SizedBox(
                            height: 190,
                            width: double.infinity,
                            child: RestaurantArtwork(items: menu)),
                      ),
                      const SizedBox(height: 14),
                      Text(restaurant.name,
                          style: Theme.of(context).textTheme.headlineLarge),
                      if (restaurant.address.isNotEmpty)
                        Text(restaurant.address),
                      const SizedBox(height: 8),
                      RatingLabel(
                          rating: state.averageRatingFor(restaurant.id),
                          count: restaurant.totalReviews),
                    ],
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                  child: TabBar(tabs: [
                Tab(text: 'Menu'),
                Tab(text: 'Reviews'),
                Tab(text: 'About'),
              ])),
            ],
            body: TabBarView(children: [
              ListView(
                  key: const PageStorageKey('menu'),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  children: [
                    status(
                        failed: state.menuLoadFailed(restaurant.id),
                        label: 'the menu',
                        empty: menu.isEmpty),
                    if (menu.isNotEmpty ||
                        (!state.menuLoadFailed(restaurant.id) &&
                            !state.discoveryMetadataLoading))
                      _MenuTab(items: menu),
                  ]),
              ListView(
                key: const PageStorageKey('reviews'),
                padding: const EdgeInsets.symmetric(vertical: 16),
                children: [
                  status(
                      failed: state.reviewsLoadFailed(restaurant.id),
                      label: 'reviews',
                      empty: reviews.isEmpty),
                  if (reviews.isNotEmpty) _RatingSummaryCard(reviews: reviews),
                  if (reviews.isNotEmpty ||
                      (!state.reviewsLoadFailed(restaurant.id) &&
                          !state.discoveryMetadataLoading))
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SentimentOverview(reviews: reviews),
                          if (reviews.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _FeedbackHighlights(reviews: reviews),
                          ],
                          const SizedBox(height: 16),
                          Wrap(spacing: 8, runSpacing: 5, children: [
                            for (final label in [
                              null,
                              'POSITIVE',
                              'NEUTRAL',
                              'NEGATIVE'
                            ])
                              ChoiceChip(
                                label: Text(label == null
                                    ? 'All reviews'
                                    : label[0] +
                                        label.substring(1).toLowerCase()),
                                selected: _sentiment == label,
                                onSelected: (_) =>
                                    setState(() => _sentiment = label),
                              ),
                          ]),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<_ReviewOrder>(
                            value: _order,
                            decoration: const InputDecoration(
                                labelText: 'Sort reviews'),
                            items: const [
                              DropdownMenuItem(
                                  value: _ReviewOrder.newest,
                                  child: Text('Most recent')),
                              DropdownMenuItem(
                                  value: _ReviewOrder.highest,
                                  child: Text('Highest rating')),
                              DropdownMenuItem(
                                  value: _ReviewOrder.lowest,
                                  child: Text('Lowest rating')),
                            ],
                            onChanged: (value) =>
                                setState(() => _order = value!),
                          ),
                          if (visible.isEmpty) ...[
                            const SizedBox(height: 16),
                            Text(reviews.isEmpty
                                ? 'No reviews yet. Share your experience.'
                                : 'No reviews match this filter.'),
                          ],
                          for (final review in visible)
                            Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: ReviewCard(review: review)),
                        ],
                      ),
                    ),
                ],
              ),
              ListView(
                  key: const PageStorageKey('about'),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  children: [_AboutTab(restaurant: restaurant)]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _FeedbackHighlights extends StatelessWidget {
  const _FeedbackHighlights({required this.reviews});
  final List<Review> reviews;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('What diners said',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              const Text('Recent review excerpts grouped by sentiment'),
              for (final (sentiment, title) in [
                ('POSITIVE', 'Positive feedback'),
                ('NEGATIVE', 'Negative feedback'),
              ]) ...[
                const SizedBox(height: 12),
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  reviews
                          .where((review) =>
                              review.sentiment == sentiment &&
                              review.text.trim().isNotEmpty)
                          .firstOrNull
                          ?.text ??
                      'No matching feedback yet.',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ],
            ],
          ),
        ),
      );
}

class _ReviewComposer extends StatefulWidget {
  const _ReviewComposer({required this.submit});
  final Future<void> Function(int stars, String text) submit;

  @override
  State<_ReviewComposer> createState() => _ReviewComposerState();
}

class _ReviewComposerState extends State<_ReviewComposer> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  int _stars = 0;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final valid = _form.currentState!.validate();
    if (_stars == 0 || !valid) {
      setState(() => _error = _stars == 0 ? 'Choose a star rating.' : null);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.submit(_stars, _text.text);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not publish your review. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: AlertDialog(
          scrollable: true,
          title: const Text('Write a review'),
          content: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your rating'),
                Wrap(children: [
                  for (var star = 1; star <= 5; star++)
                    Semantics(
                      selected: _stars == star,
                      child: IconButton(
                        tooltip: '$star out of 5 stars',
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                  _stars = star;
                                  _error = null;
                                }),
                        icon: Icon(
                            star <= _stars
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: AppColors.neutral),
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _text,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                      labelText: 'Your review', alignLabelWithHint: true),
                  minLines: 3,
                  maxLines: 5,
                  validator: (value) => value!.trim().isEmpty
                      ? 'Write a review before publishing.'
                      : null,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Semantics(
                        liveRegion: true,
                        child: Text(_error!,
                            style: const TextStyle(color: AppColors.negative))),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Publishing review'))
                    : const Text('Publish review')),
          ],
        ),
      );
}

class _MenuTab extends StatelessWidget {
  final List<MenuItem> items;
  const _MenuTab({required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
            child: Text('No menu items yet.',
                style: TextStyle(color: AppColors.grey))),
      );
    }
    return Column(
      children: items.map((item) {
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.lightGrey),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // keep badge aligned to the top-right corner

              // ── Food image from bytes ──────────────────────────────────
              BytesImage(
                bytes: item.imageBytes,
                width: 80,
                height: 80,
                borderRadius: BorderRadius.circular(10),
                placeholder: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.restaurant_menu,
                      color: AppColors.grey, size: 34),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 4),
                    Text(item.price,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppColors.primary)),
                    if (item.rating > 0)
                      Row(children: [
                        const Icon(Icons.star,
                            color: Color(0xFFFFC107), size: 14),
                        const SizedBox(width: 3),
                        Text(item.rating.toStringAsFixed(1),
                            style: const TextStyle(fontSize: 12)),
                      ]),
                    const SizedBox(height: 4),
                    Text(item.description,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textMuted)),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

// ── Rating summary card ───────────────────────────────────────────────────────
class _RatingSummaryCard extends StatelessWidget {
  final List<Review> reviews;
  const _RatingSummaryCard({required this.reviews});

  @override
  Widget build(BuildContext context) {
    final total = reviews.length;
    final avg = total > 0
        ? reviews.map((r) => r.stars).reduce((a, b) => a + b) / total
        : 0.0;

    // Count reviews per star (1–5)
    final counts = List.generate(6, (_) => 0); // index 0 unused
    for (final r in reviews) {
      if (r.stars >= 1 && r.stars <= 5) counts[r.stars]++;
    }

    // Determine if we're on a narrow screen (mobile portrait)
    final isNarrow = MediaQuery.of(context).size.width < 480;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: isNarrow
          ? Column(
              children: [
                // ── Average rating (centered on narrow screens) ──────
                _buildAverageColumn(avg, total),
                const SizedBox(height: 20),
                // ── Distribution bars ─────────────────────────────────
                _buildDistributionBars(counts, total),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Average rating (left side on wider screens) ──────
                _buildAverageColumn(avg, total),
                const SizedBox(width: 32),
                // ── Distribution bars (right side) ────────────────────
                Expanded(child: _buildDistributionBars(counts, total)),
              ],
            ),
    );
  }

  // ── Left side: average rating column ──────────────────────────────────────
  Widget _buildAverageColumn(double avg, int total) {
    return SizedBox(
      width: 120,
      child: Column(
        children: [
          Text(
            avg > 0 ? avg.toStringAsFixed(1) : '0.0',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 40,
              color: AppColors.textDark,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 6),
          // Stars
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (i) => Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Icon(
                  avg > 0 && i < avg.round() ? Icons.star : Icons.star_border,
                  color: avg > 0 ? const Color(0xFFFFC107) : AppColors.grey,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          // Total count / empty label
          Text(
            total > 0
                ? '$total rating${total == 1 ? '' : 's'}'
                : 'No ratings yet',
            style: TextStyle(
              fontSize: 12,
              color: total > 0 ? AppColors.textMuted : AppColors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // ── Right side: distribution bars ─────────────────────────────────────────
  Widget _buildDistributionBars(List<int> counts, int total) {
    return Column(
      children: List.generate(5, (i) {
        final star = 5 - i; // 5, 4, 3, 2, 1
        final count = counts[star];
        final fraction = total > 0 ? count / total : 0.0;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              // Star label
              SizedBox(
                width: 32,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('$star',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textDark)),
                    const SizedBox(width: 3),
                    const Icon(Icons.star, size: 13, color: Color(0xFFFFC107)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Progress bar
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 12,
                    backgroundColor: AppColors.lightGrey,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Color(0xFFFFC107)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Count
              SizedBox(
                width: 30,
                child: Text(
                  '$count',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

// ── Reviews tab ───────────────────────────────────────────────────────────────
class _AboutTab extends StatelessWidget {
  final Restaurant restaurant;
  const _AboutTab({required this.restaurant});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('About ${restaurant.name}',
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 12),
          _row(Icons.location_on_outlined, restaurant.address),
          const SizedBox(height: 8),
          _row(Icons.phone_outlined, restaurant.phone),
          const SizedBox(height: 8),
          _row(Icons.email_outlined, restaurant.email),
          const SizedBox(height: 8),
          _row(Icons.schedule_outlined, 'Hours unavailable'),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.grey),
        const SizedBox(width: 8),
        Expanded(
            child: Text(text,
                style:
                    const TextStyle(fontSize: 13, color: AppColors.textDark))),
      ],
    );
  }
}
