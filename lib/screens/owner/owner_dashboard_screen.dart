import 'dart:ui' show ImageFilter;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import '../../data/app_state.dart';
import '../../data/host_helper.dart';
import '../../data/aspect_analyzer.dart';
import '../../theme/app_colors.dart';

import '../../screens/auth/register_screen.dart';
import '../../screens/profile_screen.dart';
import '../../widgets/image_helper.dart';
import '../../widgets/sentiment_wordcloud.dart';
import '../../widgets/review_ui.dart';
import '../../widgets/review_analytics.dart';

const _sentimentStopWords = {
  // English common stopwords + explicit low-information terms.
  'the', 'and', 'for', 'with', 'that', 'this', 'have', 'from',
  'they', 'their', 'there', 'very', 'were', 'been', 'what', 'when', 'your',
  'you', 'but', 'not', 'are', 'was', 'had', 'has', 'our', 'out',
  'all', 'too', 'its', 'just', 'can', 'will', 'one', 'about', 'some',
  'more', 'also', 'would', 'could', 'should', 'youre', 'does', 'did',
  'because', 'after', 'before', 'while',
  // Malay common stopwords / filler terms
  'yang', 'dan', 'atau', 'di', 'ke', 'dari', 'pada', 'untuk', 'dengan',
  'ini', 'itu', 'saya', 'kami', 'anda', 'kita', 'mereka', 'dia',
  'juga', 'lagi', 'pun', 'telah', 'ada', 'tidak', 'tak', 'sekali',
  'sangat', 'terlalu',
  // Domain too-generic terms (requested)
  'tempat', 'restaurant',
};

Widget _starGlyph(bool filled, {double size = 18, Color? color}) {
  return Text(
    filled ? '★' : '☆',
    style: TextStyle(
      fontSize: size,
      color: color ?? (filled ? const Color(0xFFFFC107) : Colors.grey.shade300),
      fontWeight: FontWeight.w700,
    ),
  );
}

List<WeightedWord> _buildWordCloud(
    List<Review> reviews, String sentiment, int limit) {
  // Keyword extraction without another ML model: tokenize + preprocess + count.
  // Requirements:
  // - remove punctuation/numbers via token filtering (keep alphabetic tokens only)
  // - remove English + Malay stopwords and low-information terms
  // - de-duplicate per review for DF-like weighting (prevents one review spamming a single keyword)
  // - generate word weights based on frequency (requested)
  final tokenRegex = RegExp(r"[a-zA-Z]+");

  final Map<String, int> freq = {};

  for (final review in reviews) {
    if (review.sentiment.trim().toLowerCase() !=
        sentiment.trim().toLowerCase()) {
      continue;
    }

    final text = review.text.toLowerCase();
    final tokens = tokenRegex
        .allMatches(text)
        .map((m) => (m.group(0) ?? '').trim())
        .where((w) => w.isNotEmpty)
        .where((w) => w.length >= 3)
        .where((w) => !_sentimentStopWords.contains(w))
        .toList();

    // De-duplicate per review so repeating the same keyword in a single review
    // doesn't overweight everything.
    final uniqueTokens = tokens.toSet();
    for (final w in uniqueTokens) {
      freq[w] = (freq[w] ?? 0) + 1;
    }
  }

  if (freq.isEmpty) return [];

  final sorted = freq.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  final top = sorted.take(limit).toList();
  final maxCount = top.isNotEmpty ? top.first.value : 1;

  return top.map((e) {
    final normalized = maxCount > 0 ? (e.value / maxCount) : 0.0;
    return WeightedWord(word: e.key, weight: normalized);
  }).toList();
}

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  bool _isPremium = false;
  int _selectedTab = 0;
  Future<void> _logout() async {
    if (!await confirmSignOut(context) || !mounted) return;
    context.read<AppState>().logout();
    Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const RegisterScreen()),
        (_) => false);
  }

  void _goToProfile() {
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
  }

  // ── Add / Edit menu dialog ─────────────────────────────────────────────────
  void _showMenuDialog({MenuItem? editItem}) {
    final restaurant = context.read<AppState>().ownerRestaurant;
    if (restaurant == null) return;

    final nameCtrl = TextEditingController(text: editItem?.name ?? '');
    final priceCtrl = TextEditingController(text: editItem?.price ?? '');
    final descCtrl = TextEditingController(text: editItem?.description ?? '');
    Uint8List? pickedBytes = editItem?.imageBytes;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          Future<void> pickImage() async {
            final bytes = await ImageHelper.showPickerSheet(context);
            if (bytes != null) setDlg(() => pickedBytes = bytes);
          }

          return Dialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        editItem == null ? 'ADD MENU ITEM' : 'EDIT MENU ITEM',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ── Image picker zone ─────────────────────────────────
                  const Text('FOOD PHOTO',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: AppColors.textDark)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: pickImage,
                    child: Container(
                      width: double.infinity,
                      height: 170,
                      decoration: BoxDecoration(
                        color: AppColors.lightGrey,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.grey.withValues(alpha: 0.35),
                            width: 1.5),
                      ),
                      clipBehavior: Clip.hardEdge,
                      child: pickedBytes != null
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.memory(pickedBytes!, fit: BoxFit.cover),
                                // Overlay edit hint
                                Positioned(
                                  bottom: 0,
                                  left: 0,
                                  right: 0,
                                  child: Container(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 6),
                                    color: Colors.black.withValues(alpha: 0.45),
                                    child: const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.edit,
                                            color: Colors.white, size: 14),
                                        SizedBox(width: 6),
                                        Text('Tap to change photo',
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 12)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_photo_alternate_outlined,
                                    size: 52,
                                    color:
                                        AppColors.grey.withValues(alpha: 0.65)),
                                const SizedBox(height: 10),
                                Text('Tap to add food photo',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: AppColors.grey
                                            .withValues(alpha: 0.8))),
                                const SizedBox(height: 4),
                                Text('Gallery • Camera (mobile)',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.grey
                                            .withValues(alpha: 0.6))),
                              ],
                            ),
                    ),
                  ),

                  // Remove photo button
                  if (pickedBytes != null)
                    TextButton.icon(
                      onPressed: () => setDlg(() => pickedBytes = null),
                      icon: const Icon(Icons.delete_outline,
                          size: 16, color: Colors.red),
                      label: const Text('Remove photo',
                          style: TextStyle(color: Colors.red, fontSize: 12)),
                    ),

                  const SizedBox(height: 12),

                  // Name
                  const Text('FOOD MENU NAME',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 6),
                  _dlgField(nameCtrl, 'e.g. Nasi Kukus Ayam Berempah'),
                  const SizedBox(height: 12),

                  // Price
                  const Text('COST',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 6),
                  _dlgField(priceCtrl, 'e.g. RM 10.50'),
                  const SizedBox(height: 12),

                  // Description
                  const Text('FOOD DETAILS',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Describe this menu item...',
                      hintStyle:
                          const TextStyle(color: AppColors.grey, fontSize: 13),
                      filled: true,
                      fillColor: AppColors.lightGrey,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Actions
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel',
                            style: TextStyle(color: AppColors.grey)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          if (nameCtrl.text.trim().isEmpty ||
                              priceCtrl.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(
                              content: Text('Name and price are required.'),
                            ));
                            return;
                          }
                          final st = context.read<AppState>();
                          if (editItem == null) {
                            st.addMenuItem(
                              restaurantId: restaurant.id,
                              name: nameCtrl.text,
                              price: priceCtrl.text,
                              description: descCtrl.text,
                              imageBytes: pickedBytes,
                            );
                          } else {
                            st.editMenuItem(
                              menuItemId: editItem.id,
                              name: nameCtrl.text,
                              price: priceCtrl.text,
                              description: descCtrl.text,
                              imageBytes: pickedBytes,
                              clearImage: pickedBytes == null,
                            );
                          }
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(editItem == null
                                  ? 'Menu item added! Customers can see it now.'
                                  : 'Menu item updated!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.black,
                          foregroundColor: AppColors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        child: Text(editItem == null ? 'ADD' : 'SAVE'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _dlgField(TextEditingController ctrl, String hint) {
    return TextField(
      controller: ctrl,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.grey, fontSize: 13),
        filled: true,
        fillColor: AppColors.lightGrey,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  void _confirmDelete(String id) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Menu Item'),
        content: const Text('Delete this item?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              context.read<AppState>().deleteMenuItem(id);
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: AppColors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    final restaurant = state.ownerRestaurant;
    final reviews =
        restaurant != null ? state.reviewsFor(restaurant.id) : <Review>[];
    final menuItems =
        restaurant != null ? state.menuItemsFor(restaurant.id) : <MenuItem>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Owner dashboard'),
        actions: [
          IconButton(
              tooltip: 'Profile',
              onPressed: _goToProfile,
              icon: user?.avatarBytes == null
                  ? const Icon(Icons.person_outline)
                  : CircleAvatar(
                      radius: 14,
                      backgroundImage: MemoryImage(user!.avatarBytes!))),
          IconButton(
              tooltip: 'Sign out',
              onPressed: _logout,
              icon: const Icon(Icons.logout)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined), label: 'Overview'),
          NavigationDestination(
              icon: Icon(Icons.restaurant_menu), label: 'Menu'),
          NavigationDestination(
              icon: Icon(Icons.insights_outlined), label: 'Analytics'),
        ],
      ),
      body: SafeArea(
        child: PageWidth(
          child: RefreshIndicator(
            onRefresh: state.loadRestaurants,
            child: ListView(
              key: PageStorageKey(_selectedTab),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(24)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            user == null
                                ? 'Restaurant workspace'
                                : 'Welcome, ${user.name}',
                            style: const TextStyle(color: AppColors.white)),
                        const SizedBox(height: 6),
                        Text(restaurant?.name ?? 'Your restaurant',
                            style: Theme.of(context)
                                .textTheme
                                .headlineLarge
                                ?.copyWith(color: AppColors.white)),
                        if (restaurant != null) ...[
                          const SizedBox(height: 8),
                          Text(
                              restaurant.totalReviews == 0
                                  ? 'No ratings yet'
                                  : '? ${state.averageRatingFor(restaurant.id).toStringAsFixed(1)} ? ${restaurant.totalReviews} reviews',
                              style: const TextStyle(color: AppColors.white)),
                        ],
                      ],
                    ),
                  ),
                ),
                if (restaurant == null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: state.restaurantsLoading
                        ? const LinearProgressIndicator()
                        : Text(state.restaurantLoadFailed
                            ? 'Could not load your restaurant. Pull down to retry.'
                            : 'No restaurant is linked to this account.'),
                  )
                else if (_selectedTab != 1 &&
                    reviews.isEmpty &&
                    (state.reviewsLoadFailed(restaurant.id) ||
                        state.detailsLoading(restaurant.id) ||
                        state.discoveryMetadataLoading))
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: state.reviewsLoadFailed(restaurant.id)
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Could not load customer reviews.'),
                              TextButton(
                                onPressed: () =>
                                    state.loadRestaurantDetails(restaurant.id),
                                child: const Text('Try again'),
                              ),
                            ],
                          )
                        : const LinearProgressIndicator(
                            semanticsLabel: 'Loading customer reviews'),
                  )
                else if (_selectedTab == 0) ...[
                  _RatingSummaryCard(reviews: reviews),
                  const SizedBox(height: 12),
                  _CategoryScoresCard(reviews: reviews),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Recent reviews',
                        style: Theme.of(context).textTheme.titleLarge),
                  ),
                  const SizedBox(height: 10),
                  _ReviewsTab(reviews: reviews),
                ] else if (_selectedTab == 1)
                  _MenuTab(
                      items: menuItems,
                      onAdd: () => _showMenuDialog(),
                      onEdit: (item) => _showMenuDialog(editItem: item),
                      onDelete: _confirmDelete)
                else ...[
                  _AnalyticsTab(
                      reviews: reviews,
                      isPremium: _isPremium,
                      onUpgrade: () {
                        setState(() => _isPremium = true);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text(
                                'Premium analytics enabled for this session.')));
                      }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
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
                _buildAverageColumn(avg, total),
                const SizedBox(height: 20),
                _buildDistributionBars(counts, total),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildAverageColumn(avg, total),
                const SizedBox(width: 32),
                Expanded(child: _buildDistributionBars(counts, total)),
              ],
            ),
    );
  }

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

  Widget _buildDistributionBars(List<int> counts, int total) {
    return Column(
      children: List.generate(5, (i) {
        final star = 5 - i;
        final count = counts[star];
        final fraction = total > 0 ? count / total : 0.0;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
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

class _CategoryScoresCard extends StatelessWidget {
  final List<Review> reviews;
  const _CategoryScoresCard({required this.reviews});

  void _showAspectReviews(
      BuildContext context, String aspectKey, String label) {
    final allReviews = filterReviewsByAspect(reviews, aspectKey);

    // Compute stats for header
    final totalCount = allReviews.length;
    final positiveCount = allReviews
        .where((r) => r.sentiment.trim().toUpperCase() == 'POSITIVE')
        .length;
    final negativeCount = allReviews
        .where((r) => r.sentiment.trim().toUpperCase() == 'NEGATIVE')
        .length;
    final avgAspectRating = totalCount > 0
        ? allReviews.map((r) => r.stars).reduce((a, b) => a + b) / totalCount
        : 0.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _AspectReviewSheet(
          allReviews: allReviews,
          aspectKey: aspectKey,
          label: label,
          totalCount: totalCount,
          positiveCount: positiveCount,
          negativeCount: negativeCount,
          avgAspectRating: avgAspectRating,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = analyzeCategoryScores(reviews);

    const aspectKeys = ['food', 'service', 'price', 'cleanliness'];

    Widget aspectCard(int index) {
      final result = results[index];
      final aspect = aspectKeys[index];
      final matches = filterReviewsByAspect(reviews, aspect);
      final positive = matches.where((r) => r.sentiment == 'POSITIVE').length;
      final negative = matches.where((r) => r.sentiment == 'NEGATIVE').length;
      return Card(
        color: AppColors.backgroundGrey,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showAspectReviews(context, aspect, result.label),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      const [
                        Icons.restaurant,
                        Icons.room_service_outlined,
                        Icons.payments_outlined,
                        Icons.cleaning_services_outlined
                      ][index],
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const Spacer(),
                    const Icon(Icons.chevron_right,
                        color: AppColors.grey, size: 20),
                  ],
                ),
                const SizedBox(height: 6),
                Text(result.label,
                    style: Theme.of(context).textTheme.titleMedium),
                Text(
                    result.hasData
                        ? '${result.avgScore.toStringAsFixed(1)} / 5'
                        : '—',
                    style: const TextStyle(
                        color: AppColors.primary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (matches.isEmpty)
                  const Text('No mentions',
                      style: TextStyle(color: AppColors.grey))
                else
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      SentimentBadge('POSITIVE', count: positive),
                      SentimentBadge('NEGATIVE', count: negative),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('What diners mention',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 14),
              for (var index = 0; index < results.length; index += 2) ...[
                if (index > 0) const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: aspectCard(index)),
                      const SizedBox(width: 10),
                      Expanded(child: aspectCard(index + 1)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AISummaryCard extends StatefulWidget {
  final List<Review> reviews;
  const _AISummaryCard({required this.reviews});

  @override
  State<_AISummaryCard> createState() => _AISummaryCardState();
}

class _AISummaryCardState extends State<_AISummaryCard> {
  bool _isLoading = false;
  String? _groqSummary;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadGroqSummary();
    });
  }

  @override
  void didUpdateWidget(covariant _AISummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.reviews.length != widget.reviews.length) {
      _groqSummary = null;
      _error = null;
      _loadGroqSummary();
    }
  }

  int _request = 0;

  Future<void> _loadGroqSummary() async {
    final request = ++_request;
    if (widget.reviews.isEmpty) {
      // Keep UX: show fallback message.
      setState(() {
        _groqSummary =
            'No reviews yet. AI summary will appear once customers submit reviews.';
        _isLoading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Normalize sentiment casing once to avoid mismatches like 'positive' vs 'POSITIVE'.
      final normalizedSentiments =
          widget.reviews.map((r) => r.sentiment.trim().toUpperCase()).toList();

      final pos = normalizedSentiments.where((s) => s == 'POSITIVE').length;
      final neg = normalizedSentiments.where((s) => s == 'NEGATIVE').length;
      final total = widget.reviews.length;

      final avg =
          widget.reviews.map((r) => r.stars).reduce((a, b) => a + b) / total;

      final positiveKeywords = _buildWordCloud(widget.reviews, 'POSITIVE', 8)
          .map((entry) => entry.word)
          .toList();
      final negativeKeywords = _buildWordCloud(widget.reviews, 'NEGATIVE', 8)
          .map((entry) => entry.word)
          .toList();

      final uri = Uri.parse('${getApiBaseUrl()}/groq/summary');
      final body = {
        'totalReviews': total,
        'avgRating': avg,
        'positiveCount': pos,
        'negativeCount': neg,
        'positiveKeywords': positiveKeywords,
        'negativeKeywords': negativeKeywords,
      };

      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 25));

      if (resp.statusCode != 200) {
        throw Exception(
            'Groq summary request failed: ${resp.statusCode} ${resp.body}');
      }

      final decoded = jsonDecode(resp.body);
      final summary = decoded['summary'];
      if (summary is String && summary.trim().isNotEmpty) {
        if (!mounted || request != _request) return;
        setState(() {
          _groqSummary = summary.trim();
          _isLoading = false;
          _error = null;
        });
      } else {
        throw Exception('Invalid Groq response format');
      }
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e.toString();
        _groqSummary = null;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Text('AI Summary',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 2),
          const Text(
              'Generated by Groq from review statistics and extracted keywords',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey, fontSize: 11)),
          const SizedBox(height: 8),
          Text(
            _isLoading
                ? 'Generating summary…'
                : (_groqSummary != null
                    ? _groqSummary!
                    : 'AI summary is unavailable. Try again.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AppColors.textDark),
          ),
          if (_error != null)
            TextButton(
                onPressed: _loadGroqSummary,
                child: const Text('Retry summary')),
        ],
      ),
    );
  }
}

class _ReviewsTab extends StatelessWidget {
  const _ReviewsTab({required this.reviews});
  final List<Review> reviews;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: reviews.isEmpty
            ? const Text('No customer reviews yet.')
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final review in reviews)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ReviewCard(review: review, badgeInHeader: true)),
              ]),
      );
}

class _MenuTab extends StatelessWidget {
  final List<MenuItem> items;
  final VoidCallback onAdd;
  final ValueChanged<MenuItem> onEdit;
  final ValueChanged<String> onDelete;

  const _MenuTab({
    required this.items,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add Menu Item'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.black,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: Text(
                'No menu items yet.\nTap "Add Menu Item" to get started.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.grey, fontSize: 14),
              ),
            ),
          )
        else
          ...items.map((item) => Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Food image (bytes)
                    BytesImage(
                      bytes: item.imageBytes,
                      width: 70,
                      height: 70,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(item.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13))),
                            GestureDetector(
                                onTap: () => onEdit(item),
                                child: const Icon(Icons.edit_outlined,
                                    size: 20, color: AppColors.textDark)),
                            const SizedBox(width: 8),
                            GestureDetector(
                                onTap: () => onDelete(item.id),
                                child: const Icon(Icons.delete_outline,
                                    size: 20, color: Colors.red)),
                          ]),
                          const SizedBox(height: 4),
                          Text(item.price,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13)),
                          if (item.rating > 0)
                            Row(children: [
                              _starGlyph(true,
                                  size: 14, color: const Color(0xFFFFC107)),
                              const SizedBox(width: 3),
                              Text(item.rating.toStringAsFixed(1),
                                  style: const TextStyle(fontSize: 12)),
                            ]),
                          const SizedBox(height: 4),
                          Text(item.description,
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
      ],
    );
  }
}

class _AnalyticsTab extends StatelessWidget {
  final List<Review> reviews;
  final bool isPremium;
  final VoidCallback onUpgrade;
  const _AnalyticsTab({
    required this.reviews,
    required this.isPremium,
    required this.onUpgrade,
  });

  @override
  Widget build(BuildContext context) {
    final counts = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    for (final r in reviews) {
      counts[r.stars] = (counts[r.stars] ?? 0) + 1;
    }
    final maxCount = counts.values.reduce((a, b) => a > b ? a : b).toDouble();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── FREE: Rating Distribution ──────────────────────────────
          if (isPremium)
            _AISummaryCard(reviews: reviews)
          else
            _LockedAnalyticsPreview(
              title: 'AI Summary',
              onUnlock: onUpgrade,
            ),
          const SizedBox(height: 20),
          const Text('Rating Distribution',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          const SizedBox(height: 16),
          if (reviews.isEmpty)
            const Center(
                child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No rating data yet',
                  style: TextStyle(color: AppColors.grey)),
            ))
          else
            SizedBox(
              height: 160,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [5, 4, 3, 2, 1].map((star) {
                  final count = counts[star] ?? 0;
                  final frac = maxCount > 0 ? count / maxCount : 0.0;
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text('$count', style: const TextStyle(fontSize: 10)),
                        const SizedBox(height: 4),
                        Flexible(
                          child: FractionallySizedBox(
                            heightFactor: frac,
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                  color: const Color(0xFFFFC107),
                                  borderRadius: BorderRadius.circular(4)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text('$star★', style: const TextStyle(fontSize: 10)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

          const SizedBox(height: 24),
          SentimentOverview(reviews: reviews, showBreakdown: true),
          const SizedBox(height: 18),
          if (isPremium)
            _buildPremiumAnalytics()
          else ...[
            _LockedAnalyticsPreview(
                title: 'Sentiment Word Cloud', onUnlock: onUpgrade),
            const SizedBox(height: 12),
            _LockedAnalyticsPreview(
                title: 'AI recommendations', onUnlock: onUpgrade),
          ],
        ],
      ),
    );
  }

  Widget _buildPremiumAnalytics() {
    const premiumText = Color(0xFF1A1A2E);
    const premiumGold = Color(0xFFFFC107);

    Widget featureTitle(String title) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: premiumText,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        featureTitle('Sentiment Word Cloud'),
        const Text(
          'Terms extracted from reviews and grouped by their sentiment labels. Larger terms appear in more reviews.',
          style: TextStyle(
            fontSize: 12.5,
            color: AppColors.textMuted,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        SentimentWordCloud(
          positiveWords: reviews.isEmpty
              ? const []
              : _buildWordCloud(reviews, 'POSITIVE', 12),
          negativeWords: reviews.isEmpty
              ? const []
              : _buildWordCloud(reviews, 'NEGATIVE', 12),
        ),
        const SizedBox(height: 18),
        _AISuggestionsCard(reviews: reviews),
        const SizedBox(height: 18),
        Container(
            height: 1,
            width: double.infinity,
            color: premiumGold.withValues(alpha: 0.35)),
      ],
    );
  }
}

class _LockedAnalyticsPreview extends StatelessWidget {
  const _LockedAnalyticsPreview({required this.title, required this.onUnlock});

  final String title;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Card(
          color: AppColors.backgroundGrey,
          clipBehavior: Clip.antiAlias,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            for (final width in [.94, .76, .88, .63, .91])
                              FractionallySizedBox(
                                widthFactor: width,
                                child: Container(
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary
                                        .withValues(alpha: .38),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: onUnlock,
                      icon: const Icon(Icons.lock_outline, size: 18),
                      label: const Text('Unlock premium analytics',
                          textAlign: TextAlign.center),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _AISuggestionsCard extends StatefulWidget {
  final List<Review> reviews;
  const _AISuggestionsCard({required this.reviews});

  @override
  State<_AISuggestionsCard> createState() => _AISuggestionsCardState();
}

class _AISuggestionsCardState extends State<_AISuggestionsCard> {
  bool _isLoading = false;
  Map<String, List<String>>? _suggestions;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadSuggestions();
    });
  }

  @override
  void didUpdateWidget(covariant _AISuggestionsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reviews.length != widget.reviews.length) {
      _suggestions = null;
      _error = null;
      _loadSuggestions();
    }
  }

  int _request = 0;

  Future<void> _loadSuggestions() async {
    final request = ++_request;
    if (widget.reviews.isEmpty) {
      setState(() {
        _suggestions = null;
        _isLoading = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final pos = widget.reviews
          .where((r) => r.sentiment.trim().toUpperCase() == 'POSITIVE')
          .length;
      final neg = widget.reviews
          .where((r) => r.sentiment.trim().toUpperCase() == 'NEGATIVE')
          .length;
      final total = widget.reviews.length;
      final avg =
          widget.reviews.map((r) => r.stars).reduce((a, b) => a + b) / total;

      final posKeywords = _buildWordCloud(widget.reviews, 'POSITIVE', 8)
          .map((entry) => entry.word)
          .toList();
      final negKeywords = _buildWordCloud(widget.reviews, 'NEGATIVE', 8)
          .map((entry) => entry.word)
          .toList();

      final body = {
        'totalReviews': total,
        'avgRating': avg,
        'positiveCount': pos,
        'negativeCount': neg,
        'positiveKeywords': posKeywords,
        'negativeKeywords': negKeywords,
      };

      final flaskBaseUrl = getApiBaseUrl();
      final uri = Uri.parse('$flaskBaseUrl/groq/suggestions');

      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 25));

      if (resp.statusCode != 200) {
        String? serverMessage;
        try {
          final errorBody = jsonDecode(resp.body);
          if (errorBody is Map && errorBody['error'] is String) {
            serverMessage = errorBody['error'] as String;
          }
        } on FormatException {
          // Non-JSON error responses still report the HTTP status below.
        }
        final statusMessage =
            'Groq suggestions request failed: ${resp.statusCode}';
        throw Exception(serverMessage == null
            ? statusMessage
            : '$statusMessage ($serverMessage)');
      }

      final decoded = jsonDecode(resp.body);
      final suggestions = decoded['suggestions'];
      if (suggestions is Map) {
        final parsed = <String, List<String>>{};
        for (final key in [
          'Strengths',
          'Areas to Improve',
          'Recommended Actions'
        ]) {
          if (suggestions[key] is List) {
            parsed[key] =
                (suggestions[key] as List).map((e) => e.toString()).toList();
          } else {
            parsed[key] = [];
          }
        }
        if (!mounted || request != _request) return;
        setState(() {
          _suggestions = parsed;
          _isLoading = false;
          _error = null;
        });
      } else {
        throw Exception('Invalid suggestions response format');
      }
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e.toString();
        _suggestions = null;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggestions = _suggestions ?? const <String, List<String>>{};
    const sections = [
      (
        'Recommended Actions',
        'Next steps',
        Icons.arrow_outward,
        AppColors.primary
      ),
      (
        'Areas to Improve',
        'Needs attention',
        Icons.flag_outlined,
        AppColors.negative
      ),
      (
        'Strengths',
        'What works',
        Icons.check_circle_outline,
        AppColors.positive
      ),
    ];
    final hasSuggestions = suggestions.values.any((items) => items.isNotEmpty);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('AI recommendations', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('Generated from customer review feedback',
                style: TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 14),
            if (_isLoading)
              const LinearProgressIndicator(
                  semanticsLabel: 'Loading recommendations')
            else if (_error != null) ...[
              const Text('Recommendations are unavailable.'),
              Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _loadSuggestions,
                    child: const Text('Try again'),
                  )),
            ] else if (!hasSuggestions)
              const Text(
                  'Recommendations will appear when feedback is available.')
            else
              for (final (key, title, icon, color) in sections)
                if (suggestions[key]?.isNotEmpty ?? false) ...[
                  const Divider(height: 24),
                  Row(children: [
                    Icon(icon, size: 20, color: color),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(title, style: theme.textTheme.titleMedium)),
                  ]),
                  for (final item in suggestions[key]!)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, left: 28),
                      child: Text(item),
                    ),
                ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Aspect Review Bottom Sheet (with interactive filter chips)
// ─────────────────────────────────────────────────────────────────────────────
class _AspectReviewSheet extends StatefulWidget {
  final List<Review> allReviews;
  final String aspectKey;
  final String label;
  final int totalCount;
  final int positiveCount;
  final int negativeCount;
  final double avgAspectRating;

  const _AspectReviewSheet({
    required this.allReviews,
    required this.aspectKey,
    required this.label,
    required this.totalCount,
    required this.positiveCount,
    required this.negativeCount,
    required this.avgAspectRating,
  });

  @override
  State<_AspectReviewSheet> createState() => _AspectReviewSheetState();
}

class _AspectReviewSheetState extends State<_AspectReviewSheet> {
  String _filter = 'all'; // 'all', 'positive', 'negative'

  List<Review> get _filteredReviews {
    switch (_filter) {
      case 'positive':
        return widget.allReviews
            .where((r) => r.sentiment.trim().toUpperCase() == 'POSITIVE')
            .toList();
      case 'negative':
        return widget.allReviews
            .where((r) => r.sentiment.trim().toUpperCase() == 'NEGATIVE')
            .toList();
      default:
        return widget.allReviews;
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayed = _filteredReviews;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      minChildSize: 0.3,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFFFFFFF),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Drag handle ─────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD0D0D0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),

              // ── Header section ──────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Aspect title - 24px semi-bold
                    Text(
                      '${widget.label} Reviews',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 24,
                        color: Color(0xFF1A1A2E),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Total reviews
                    Text(
                      '${widget.totalCount} Review${widget.totalCount == 1 ? '' : 's'}',
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Interactive filter chips
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip(
                            label: 'All (${widget.totalCount})',
                            isActive: _filter == 'all',
                            activeColor: const Color(0xFF1565C0),
                          ),
                          const SizedBox(width: 10),
                          _buildFilterChip(
                            label: 'Positive (${widget.positiveCount})',
                            isActive: _filter == 'positive',
                            activeColor: const Color(0xFF2E7D32),
                          ),
                          const SizedBox(width: 10),
                          _buildFilterChip(
                            label: 'Negative (${widget.negativeCount})',
                            isActive: _filter == 'negative',
                            activeColor: const Color(0xFFD32F2F),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(height: 1, color: Color(0xFFE5E7EB)),
                    const SizedBox(height: 16),
                  ],
                ),
              ),

              // ── Review list ─────────────────────────────────────────
              if (displayed.isEmpty)
                const Expanded(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No reviews found for this filter',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF9CA3AF),
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: displayed.length,
                    itemBuilder: (ctx, i) {
                      final r = displayed[i];
                      final isPos =
                          r.sentiment.trim().toUpperCase() == 'POSITIVE';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F9FA),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Top row: stars (left) + sentiment badge (right)
                            Row(
                              children: [
                                // Stars
                                Row(
                                  children: List.generate(
                                    5,
                                    (starI) => Padding(
                                      padding: const EdgeInsets.only(right: 2),
                                      child: Icon(
                                        starI < r.stars
                                            ? Icons.star
                                            : Icons.star_border,
                                        color: const Color(0xFFFFC107),
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                // Sentiment badge (top-right)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isPos
                                        ? const Color(0xFFDFF5E1)
                                        : const Color(0xFFFDE2E2),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    isPos ? 'POSITIVE' : 'NEGATIVE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isPos
                                          ? const Color(0xFF2E7D32)
                                          : const Color(0xFFC62828),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            // Highlighted review text
                            buildHighlightedReviewText(r.text,
                                aspectKey: widget.aspectKey),
                            const SizedBox(height: 8),
                            // Guest name
                            Text(
                              r.customerName,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF9CA3AF),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isActive,
    required Color activeColor,
  }) {
    return GestureDetector(
      onTap: () {
        setState(() {
          switch (label.split(' ').first.toLowerCase()) {
            case 'all':
              _filter = 'all';
              break;
            case 'positive':
              _filter = 'positive';
              break;
            case 'negative':
              _filter = 'negative';
              break;
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? activeColor : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(20),
          boxShadow: isActive
              ? [
                  BoxShadow(
                      color: activeColor.withValues(alpha: 0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2))
                ]
              : [],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isActive ? Colors.white : const Color(0xFF6B7280),
          ),
        ),
      ),
    );
  }
}
