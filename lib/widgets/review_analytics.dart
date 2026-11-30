import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../theme/app_colors.dart';

class SentimentOverview extends StatelessWidget {
  const SentimentOverview(
      {super.key, required this.reviews, this.showBreakdown = false});
  final bool showBreakdown;
  final List<Review> reviews;

  @override
  Widget build(BuildContext context) {
    final counts = <String, int>{};
    for (final review in reviews) {
      final label = review.sentiment.trim().toUpperCase();
      final key = const ['POSITIVE', 'NEGATIVE', 'NEUTRAL'].contains(label)
          ? label
          : 'UNCLASSIFIED';
      counts.update(key, (count) => count + 1, ifAbsent: () => 1);
    }
    const groups = {
      'POSITIVE': AppColors.positive,
      'NEUTRAL': AppColors.neutral,
      'NEGATIVE': AppColors.negative,
      'UNCLASSIFIED': AppColors.grey,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sentiment distribution',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (reviews.isEmpty)
              const Text('Sentiment will appear after the first review.')
            else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                    height: showBreakdown ? 20 : 12,
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final group in groups.entries)
                            if ((counts[group.key] ?? 0) > 0)
                              Expanded(
                                  flex: counts[group.key]!,
                                  child: ColoredBox(color: group.value)),
                        ])),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  for (final entry in groups.entries)
                    if (entry.key != 'UNCLASSIFIED' ||
                        counts.containsKey(entry.key))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Icon(Icons.circle, size: 9, color: entry.value),
                            Text(entry.key[0] +
                                entry.key.substring(1).toLowerCase()),
                            Text(
                              '${((counts[entry.key] ?? 0) * 100 / reviews.length).round()}%',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text('(${counts[entry.key] ?? 0})',
                                style: const TextStyle(
                                    color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
