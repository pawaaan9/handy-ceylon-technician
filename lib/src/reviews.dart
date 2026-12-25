import 'package:flutter/material.dart';
import 'package:handy_core/handy_core.dart';

/// What customers said. A technician can't change a review, only report one.
class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.app.t;
    return SubPage(
      title: t('Reviews'),
      body: PagedList(
        screen: 'technician/reviews',
        pageIn: 'page',
        header: (context, answer) => (answer.child('rating') ?? const {}).whole('count') == 0
            ? const SizedBox.shrink()
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Panel(child: RatingSummary(rating: answer.child('rating')!)),
                gap12,
                Text(t("From customers whose jobs you completed. You can't change a review, but you can report one that's abusive or dishonest."), style: context.text.bodySmall),
                gap16,
              ]),
        empty: EmptyState(icon: LucideIcons.star, title: t('No reviews yet'), body: t("Customers can review a job once they've confirmed it's finished.")),
        item: (context, r) => ReviewCard(review: r),
      ),
    );
  }
}
