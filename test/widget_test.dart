import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:restaurant_review/data/app_state.dart';
import 'package:restaurant_review/main.dart';

class _TestState extends AppState {
  final restaurant = Restaurant(
    id: 'table-1',
    ownerId: 'owner-1',
    name: 'Test Kitchen',
    address: 'Kota Bharu',
    phone: '',
    email: '',
    averageRating: 4,
    totalReviews: 2,
  );
  final reviews = [
    Review(
        id: 'r-1',
        restaurantId: 'table-1',
        customerName: 'First diner',
        stars: 5,
        text: 'Fresh herbs',
        sentiment: 'POSITIVE',
        createdAt: DateTime(2026, 11)),
    Review(
        id: 'r-2',
        restaurantId: 'table-1',
        customerName: 'Second diner',
        stars: 3,
        text: 'Quiet room',
        sentiment: 'NEUTRAL',
        createdAt: DateTime(2026, 12)),
  ];
  bool owner = false;

  @override
  bool get isOwner => owner;

  @override
  List<Restaurant> get restaurants => [restaurant];

  @override
  AppUser? get currentUser => owner
      ? AppUser(
          id: 'owner-1',
          name: 'Pat',
          email: 'owner@example.test',
          password: '',
          isOwner: true,
          restaurantId: restaurant.id)
      : null;

  @override
  Restaurant? get ownerRestaurant => owner ? restaurant : null;

  @override
  List<Review> reviewsFor(String restaurantId) => reviews;

  @override
  Future<void> loadRestaurants() async {
    restaurantsLoading = false;
    discoveryMetadataLoading = false;
  }

  @override
  Future<String?> login({
    required String email,
    required String password,
    required bool isOwner,
  }) async {
    owner = isOwner;
    return null;
  }

  @override
  Future<void> addReview({
    required String restaurantId,
    required int stars,
    required String text,
  }) async {
    reviews.insert(
        0,
        Review(
          id: 'new',
          restaurantId: restaurantId,
          customerName: 'Guest',
          stars: stars,
          text: text,
          sentiment: 'POSITIVE',
        ));
    notifyListeners();
  }
}

Future<void> _launch(WidgetTester tester, _TestState state, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  addTearDown(state.dispose);
  await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state, child: const MyApp()));
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
      'guest searches, filters reviews and publishes from a small screen',
      (tester) async {
    final state = _TestState();
    await _launch(tester, state, const Size(320, 640));
    final guest = find.text('Browse as guest');
    await tester.scrollUntilVisible(
      guest,
      160,
      scrollable: find
          .descendant(
              of: find.byType(ListView), matching: find.byType(Scrollable))
          .first,
    );
    await _tapText(tester, 'Browse as guest');
    final search = find.byType(TextField);
    await tester.enterText(search, 'Kota Bharu');
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await _tapText(tester, 'Test Kitchen');
    expect(find.text('Write a review'), findsOneWidget);
    await _tapText(tester, 'Reviews');
    final neutral = find.widgetWithText(ChoiceChip, 'Neutral');
    for (var attempt = 0;
        attempt < 8 && neutral.hitTestable().evaluate().isEmpty;
        attempt++) {
      await tester.dragFrom(const Offset(160, 450), const Offset(0, -180));
      await tester.pumpAndSettle();
    }
    expect(neutral.hitTestable(), findsOneWidget);
    await tester.tap(neutral);
    await tester.pumpAndSettle();
    expect(find.text('First diner'), findsNothing);

    await _tapText(tester, 'Write a review');
    await _tapText(tester, 'Publish review');
    expect(find.text('Choose a star rating.'), findsOneWidget);
    await tester.tap(find.byTooltip('4 out of 5 stars'));
    await tester.enterText(find.byType(TextFormField), 'I enjoyed the meal.');
    await _tapText(tester, 'Publish review');
    expect(state.reviews.first.text, 'I enjoyed the meal.');
    expect(find.text('Your review has been published.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('owner role opens analytics and account settings on a tablet',
      (tester) async {
    await _launch(tester, _TestState(), const Size(900, 1050));
    await _tapText(tester, 'Already have an account? Sign in');
    await _tapText(tester, 'Owner');
    await _tapText(tester, 'Sign in');
    expect(find.text('Enter a valid email.'), findsOneWidget);
    await tester.enterText(
        find.byType(TextFormField).at(0), 'owner@example.test');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await _tapText(tester, 'Sign in');
    expect(find.text('Owner dashboard'), findsOneWidget);
    expect(find.text('Sentiment distribution'), findsNothing);
    expect(find.text('AI Summary'), findsNothing);
    final food = tester.getTopLeft(find.text('Food'));
    final service = tester.getTopLeft(find.text('Service'));
    final price = tester.getTopLeft(find.text('Price'));
    final cleanliness = tester.getTopLeft(find.text('Cleanliness'));
    expect(food.dy, service.dy);
    expect(price.dy, cleanliness.dy);
    expect(food.dx, price.dx);
    expect(service.dx, cleanliness.dx);
    expect(price.dy, greaterThan(food.dy));
    await _tapText(tester, 'Analytics');
    expect(find.text('Review trends'), findsNothing);
    final sentiment = find.text('Sentiment distribution');
    await tester.scrollUntilVisible(sentiment, 200,
        scrollable: find.byType(Scrollable).first);
    expect(sentiment, findsOneWidget);
    final rating = tester.getTopLeft(find.text('Rating Distribution'));
    final summary = tester.getTopLeft(find.text('AI Summary'));
    expect(summary.dy, lessThan(rating.dy));
    expect(tester.getTopLeft(sentiment).dy, greaterThan(summary.dy));
    expect(find.byType(ImageFiltered), findsNWidgets(3));
    expect(find.text('Sentiment Word Cloud'), findsOneWidget);
    expect(find.text('AI recommendations'), findsOneWidget);
    await tester.tap(find.byTooltip('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Account settings'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
