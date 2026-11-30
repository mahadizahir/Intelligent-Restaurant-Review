import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../theme/app_colors.dart';

class RestaurantArtwork extends StatelessWidget {
  const RestaurantArtwork({super.key, required this.items});
  final List<MenuItem> items;

  @override
  Widget build(BuildContext context) {
    final photos = items.where((item) => item.imageBytes != null);
    const fallback = ColoredBox(
      color: Color(0xFFDCEAE1),
      child: Center(
          child: Icon(Icons.restaurant_outlined,
              color: AppColors.primary, size: 54)),
    );
    if (photos.isEmpty) return fallback;
    final item = photos.first;
    return Image.memory(item.imageBytes!,
        fit: BoxFit.cover,
        semanticLabel: item.name,
        errorBuilder: (_, __, ___) => fallback);
  }
}

class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.rating, required this.count});
  final double rating;
  final int count;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 5,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.star_rounded, color: AppColors.neutral, size: 19),
          Text(count == 0 ? 'Unrated' : rating.toStringAsFixed(1),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('($count)', style: const TextStyle(color: AppColors.textMuted)),
        ],
      );
}

class SentimentBadge extends StatelessWidget {
  const SentimentBadge(this.sentiment, {super.key, this.count});
  final int? count;
  final String sentiment;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (sentiment.trim().toUpperCase()) {
      'POSITIVE' => ('Positive', AppColors.positive),
      'NEGATIVE' => ('Negative', AppColors.negative),
      'NEUTRAL' => ('Neutral', AppColors.neutral),
      _ => ('Unclassified', AppColors.grey),
    };
    return Container(
      padding: count == null
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5)
          : const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(20)),
      child: Text(count == null ? label : '$label $count',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w700,
            fontSize: count == null ? null : 11,
          )),
    );
  }
}

class ReviewCard extends StatelessWidget {
  const ReviewCard(
      {super.key, required this.review, this.badgeInHeader = false});
  final bool badgeInHeader;
  final Review review;

  @override
  Widget build(BuildContext context) {
    final date = review.createdAt;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: Text(review.customerName,
                        style: Theme.of(context).textTheme.titleMedium)),
                if (badgeInHeader) ...[
                  const SizedBox(width: 8),
                  Flexible(
                      child: Align(
                          alignment: Alignment.topRight,
                          child: SentimentBadge(review.sentiment))),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('★ ${review.stars}/5',
                    style: const TextStyle(color: AppColors.neutral)),
                if (date != null)
                  Text(
                      MaterialLocalizations.of(context).formatMediumDate(date)),
                if (!badgeInHeader) SentimentBadge(review.sentiment),
              ],
            ),
            const SizedBox(height: 10),
            Text(review.text),
          ],
        ),
      ),
    );
  }
}

class PageWidth extends StatelessWidget {
  const PageWidth({super.key, required this.child, this.width = 900});
  final Widget child;
  final double width;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width), child: child),
      );
}

Future<bool> confirmSignOut(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sign out')),
        ],
      ),
    ) ??
    false;
