// ─────────────────────────────────────────────────────────────────────────────
// APP STATE – connected to Flask API + MySQL database
// Flutter → Flask API → MySQL/phpMyAdmin
// ─────────────────────────────────────────────────────────────────────────────
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'host_helper.dart';

// ── Models ───────────────────────────────────────────────────────────────────

class AppUser {
  final String id;
  String name;
  String email;
  final String password;
  final bool isOwner;
  final String? restaurantId;
  String phone;
  Uint8List? avatarBytes;

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.isOwner,
    this.restaurantId,
    this.phone = '',
    this.avatarBytes,
  });
}

class Restaurant {
  final String id;
  final String ownerId;
  String name;
  String address;
  String phone;
  String email;
  double averageRating;
  int totalReviews;

  Restaurant({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.address,
    required this.phone,
    required this.email,
    this.averageRating = 0.0,
    this.totalReviews = 0,
  });
}

class MenuItem {
  final String id;
  final String restaurantId;
  String name;
  String price;
  String description;
  double rating;
  Uint8List? imageBytes;
  final String category;

  MenuItem({
    required this.id,
    required this.restaurantId,
    required this.name,
    required this.price,
    required this.description,
    this.rating = 0.0,
    this.imageBytes,
    this.category = '',
  });
}

class Review {
  final String id;
  final String restaurantId;
  final String customerName;
  final int stars;
  final String text;
  final String sentiment;
  final DateTime? createdAt;
  final String? userId;

  Review({
    required this.id,
    required this.restaurantId,
    required this.customerName,
    required this.stars,
    required this.text,
    required this.sentiment,
    this.createdAt,
    this.userId,
  });
}

// ── AppState ──────────────────────────────────────────────────────────────────

class AppState extends ChangeNotifier {
  final List<AppUser> _users = [];
  final List<Restaurant> _restaurants = [];
  final List<MenuItem> _menuItems = [];
  final List<Review> _reviews = [];

  AppState() {
    loadRestaurants();
  }

  static String get _apiBaseUrl => getApiBaseUrl();

  AppUser? _currentUser;
  AppUser? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isOwner => _currentUser?.isOwner ?? false;

  List<Restaurant> get restaurants => List.unmodifiable(_restaurants);

  List<MenuItem> menuItemsFor(String restaurantId) =>
      _menuItems.where((m) => m.restaurantId == restaurantId).toList();

  List<Review> reviewsFor(String restaurantId) =>
      _reviews.where((r) => r.restaurantId == restaurantId).toList();

  Restaurant? get ownerRestaurant {
    if (_currentUser == null || !_currentUser!.isOwner) return null;
    try {
      return _restaurants.firstWhere((r) => r.id == _currentUser!.restaurantId);
    } catch (_) {
      return null;
    }
  }

  double averageRatingFor(String restaurantId) {
    final reviews = reviewsFor(restaurantId);
    if (reviews.isNotEmpty) {
      return reviews.map((r) => r.stars).reduce((a, b) => a + b) /
          reviews.length;
    }
    try {
      return _restaurants.firstWhere((r) => r.id == restaurantId).averageRating;
    } catch (_) {
      return 0.0;
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }

  int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  String _formatPrice(dynamic value) {
    final text = value?.toString().trim() ?? '0.00';
    if (text.toUpperCase().startsWith('RM')) return text;
    return 'RM $text';
  }

  String _responseError(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      if (body is Map && body['error'] != null) return body['error'].toString();
      if (body is Map && body['message'] != null) {
        return body['message'].toString();
      }
    } catch (_) {}
    return 'Server error: ${response.statusCode}';
  }

  AppUser _parseUser(Map<String, dynamic> json, String password) {
    final isOwner = json['isOwner'] == true || json['role'] == 'owner';
    return AppUser(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      password: password,
      isOwner: isOwner,
      restaurantId: json['restaurantId']?.toString(),
      phone: json['phone']?.toString() ?? '',
    );
  }

  Restaurant _parseRestaurant(Map<String, dynamic> json) {
    return Restaurant(
      id: json['id']?.toString() ?? '',
      ownerId:
          json['owner_id']?.toString() ?? json['ownerId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      averageRating: _toDouble(json['average_rating'] ?? json['averageRating']),
      totalReviews: _toInt(json['total_reviews'] ?? json['totalReviews']),
    );
  }

  MenuItem _parseMenuItem(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id']?.toString() ?? '',
      restaurantId: json['restaurant_id']?.toString() ??
          json['restaurantId']?.toString() ??
          '',
      name: json['name']?.toString() ?? '',
      price: _formatPrice(json['price']),
      description: json['description']?.toString() ?? '',
      rating: _toDouble(json['rating']),
      category: json['category']?.toString().trim() ?? '',
    );
  }

  Review _parseReview(Map<String, dynamic> json) {
    return Review(
      id: json['id']?.toString() ?? '',
      restaurantId: json['restaurant_id']?.toString() ??
          json['restaurantId']?.toString() ??
          '',
      customerName: json['customer_name']?.toString() ??
          json['customerName']?.toString() ??
          'Guest',
      stars: _toInt(json['rating'] ?? json['stars']),
      text: json['comment']?.toString() ?? json['text']?.toString() ?? '',
      sentiment: (json['sentiment']?.toString() ?? '').trim().toUpperCase(),
      userId: (json['user_id'] ?? json['userId'])?.toString(),
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }

  // ── Load data from database ────────────────────────────────────────────────

  bool restaurantsLoading = true;
  bool restaurantLoadFailed = false;
  Future<void>? _restaurantRequest;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Future<void> loadRestaurants() =>
      _restaurantRequest ??= _fetchRestaurants().whenComplete(() {
        _restaurantRequest = null;
      });

  Future<void> _fetchRestaurants() async {
    restaurantsLoading = true;
    discoveryMetadataLoading = true;
    restaurantLoadFailed = false;
    notifyListeners();

    try {
      final response = await http
          .get(Uri.parse('$_apiBaseUrl/restaurants'))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw StateError('Restaurant request failed');
      }
      final body = jsonDecode(response.body) as List;
      final restaurants = body
          .whereType<Map>()
          .map((row) => _parseRestaurant(Map<String, dynamic>.from(row)))
          .toList();

      _restaurants
        ..clear()
        ..addAll(restaurants);
      restaurantsLoading = false;
      notifyListeners();

      // Limit concurrent requests when filling discovery metadata.
      for (var offset = 0; offset < restaurants.length; offset += 4) {
        if (_disposed) break;
        await Future.wait(restaurants.skip(offset).take(4).map(
              (restaurant) =>
                  loadRestaurantDetails(restaurant.id, notify: false),
            ));
        notifyListeners();
      }
    } catch (_) {
      restaurantLoadFailed = true;
    } finally {
      restaurantsLoading = false;
      discoveryMetadataLoading = false;
      notifyListeners();
    }
  }

  final _menuErrors = <String>{};
  final _reviewErrors = <String>{};
  final _loadingDetails = <String, Future<void>>{};
  bool discoveryMetadataLoading = true;

  bool menuLoadFailed(String id) => _menuErrors.contains(id);
  bool reviewsLoadFailed(String id) => _reviewErrors.contains(id);
  bool detailsLoading(String id) => _loadingDetails.containsKey(id);

  Future<void> loadRestaurantDetails(String restaurantId,
      {bool notify = true}) {
    final request = _loadingDetails.putIfAbsent(restaurantId, () async {
      try {
        await Future.wait(
            [_fetchMenu(restaurantId), _fetchReviews(restaurantId)]);
      } finally {
        _loadingDetails.remove(restaurantId);
      }
    });
    if (!notify) return request;
    notifyListeners();
    return request.whenComplete(notifyListeners);
  }

  Future<List<dynamic>> _fetchList(String path) async {
    final response = await http
        .get(Uri.parse('$_apiBaseUrl/$path'))
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw StateError('Request failed');
    return jsonDecode(response.body) as List;
  }

  Future<void> _fetchMenu(String id) async {
    try {
      final body = await _fetchList('restaurants/$id/menu');
      final photos = {
        for (final item in menuItemsFor(id)) item.id: item.imageBytes
      };
      final items = body.whereType<Map>().map((row) {
        final item = _parseMenuItem(Map<String, dynamic>.from(row));
        item.imageBytes = photos[item.id];
        return item;
      }).toList();
      _menuItems.removeWhere((item) => item.restaurantId == id);
      _menuItems.addAll(items);
      _menuErrors.remove(id);
    } catch (_) {
      _menuErrors.add(id);
    }
  }

  Future<void> _fetchReviews(String id) async {
    try {
      final body = await _fetchList('restaurants/$id/reviews');
      final reviews = body
          .whereType<Map>()
          .map((row) => _parseReview(Map<String, dynamic>.from(row)))
          .toList();
      _reviews.removeWhere((review) => review.restaurantId == id);
      _reviews.addAll(reviews);
      final restaurant =
          _restaurants.where((item) => item.id == id).firstOrNull;
      if (restaurant != null) {
        restaurant.totalReviews = reviews.length;
        restaurant.averageRating = reviews.isEmpty
            ? 0
            : reviews.fold<int>(0, (sum, review) => sum + review.stars) /
                reviews.length;
      }
      _reviewErrors.remove(id);
    } catch (_) {
      _reviewErrors.add(id);
    }
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  Future<String?> register({
    required String name,
    required String email,
    required String password,
    required bool isOwner,
    String address = '',
    String phone = '',
  }) async {
    final trimEmail = email.trim().toLowerCase();
    if (name.trim().isEmpty) return 'Name cannot be empty.';
    if (trimEmail.isEmpty) return 'Email cannot be empty.';
    if (password.length < 6) return 'Password must be at least 6 characters.';

    try {
      final response = await http
          .post(
            Uri.parse('$_apiBaseUrl/auth/register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': name.trim(),
              'email': trimEmail,
              'password': password,
              'isOwner': isOwner,
              'address': address.trim(),
              'phone': phone.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 201) return _responseError(response);

      final body = jsonDecode(response.body);
      final userJson = Map<String, dynamic>.from(body['user']);
      _currentUser = _parseUser(userJson, password);
      _users.removeWhere((u) => u.id == _currentUser!.id);
      _users.add(_currentUser!);

      await loadRestaurants();
      notifyListeners();
      return null;
    } catch (e) {
      return 'Cannot connect to server. Make sure Flask API is running.';
    }
  }

  Future<String?> login({
    required String email,
    required String password,
    required bool isOwner,
  }) async {
    final trimEmail = email.trim().toLowerCase();
    if (trimEmail.isEmpty) return 'Email cannot be empty.';
    if (password.isEmpty) return 'Password cannot be empty.';

    try {
      final response = await http
          .post(
            Uri.parse('$_apiBaseUrl/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': trimEmail,
              'password': password,
              'isOwner': isOwner,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return _responseError(response);

      final body = jsonDecode(response.body);
      final userJson = Map<String, dynamic>.from(body['user']);
      _currentUser = _parseUser(userJson, password);
      _users.removeWhere((u) => u.id == _currentUser!.id);
      _users.add(_currentUser!);

      await loadRestaurants();
      if (_currentUser!.restaurantId != null) {
        await loadRestaurantDetails(_currentUser!.restaurantId!);
      }
      notifyListeners();
      return null;
    } catch (e) {
      return 'Cannot connect to server. Make sure Flask API is running.';
    }
  }

  void logout() {
    _currentUser = null;
    notifyListeners();
  }

  // ── Profile ───────────────────────────────────────────────────────────────

  void updateProfile({
    required String name,
    required String phone,
    Uint8List? avatarBytes,
  }) {
    if (_currentUser == null) return;
    _currentUser!.name = name.trim();
    _currentUser!.phone = phone.trim();
    if (avatarBytes != null) _currentUser!.avatarBytes = avatarBytes;

    if (_currentUser!.isOwner) {
      final idx =
          _restaurants.indexWhere((r) => r.id == _currentUser!.restaurantId);
      if (idx != -1) _restaurants[idx].name = name.trim();
    }
    notifyListeners();
  }

  // ── Menu ──────────────────────────────────────────────────────────────────

  Future<void> addMenuItem({
    required String restaurantId,
    required String name,
    required String price,
    required String description,
    Uint8List? imageBytes,
  }) async {
    String id = 'm_${DateTime.now().millisecondsSinceEpoch}';

    try {
      final response = await http.post(
        Uri.parse('$_apiBaseUrl/menu-items'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'restaurantId': restaurantId,
          'name': name.trim(),
          'price': price.trim(),
          'description': description.trim(),
        }),
      );
      if (response.statusCode == 201) {
        final body = jsonDecode(response.body);
        id = body['id']?.toString() ?? id;
      }
    } catch (_) {}

    _menuItems.add(MenuItem(
      id: id,
      restaurantId: restaurantId,
      name: name.trim(),
      price: price.trim(),
      description: description.trim(),
      rating: 0.0,
      imageBytes: imageBytes,
    ));
    notifyListeners();
  }

  void editMenuItem({
    required String menuItemId,
    required String name,
    required String price,
    required String description,
    Uint8List? imageBytes,
    bool clearImage = false,
  }) {
    final idx = _menuItems.indexWhere((m) => m.id == menuItemId);
    if (idx == -1) return;
    final old = _menuItems[idx];
    _menuItems[idx] = MenuItem(
      id: old.id,
      restaurantId: old.restaurantId,
      name: name.trim(),
      price: price.trim(),
      description: description.trim(),
      rating: old.rating,
      category: old.category,
      imageBytes: clearImage ? null : (imageBytes ?? old.imageBytes),
    );
    notifyListeners();
  }

  void deleteMenuItem(String menuItemId) {
    _menuItems.removeWhere((m) => m.id == menuItemId);
    notifyListeners();
  }

  // ── Reviews ───────────────────────────────────────────────────────────────

  Future<void> addReview({
    required String restaurantId,
    required int stars,
    required String text,
  }) async {
    final author = _currentUser;
    final response = await http.post(
      Uri.parse('$_apiBaseUrl/reviews'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'restaurantId': restaurantId,
        'userId': author?.id,
        'customerName': author?.name ?? 'Guest',
        'stars': stars,
        'text': text.trim(),
      }),
    );

    if (response.statusCode != 201) {
      throw Exception(_responseError(response));
    }

    await _loadingDetails[restaurantId];
    final body = jsonDecode(response.body);
    final reviewJson = Map<String, dynamic>.from(body['review']);
    final review = _parseReview({...reviewJson, 'userId': author?.id});

    _reviews.removeWhere((r) => r.id == review.id);
    _reviews.insert(0, review);

    final index = _restaurants.indexWhere((r) => r.id == restaurantId);
    if (index != -1) {
      final restaurant = _restaurants[index];
      final reviews = reviewsFor(restaurantId);
      if (!_reviewErrors.contains(restaurantId) &&
          reviews.length >= restaurant.totalReviews) {
        restaurant.totalReviews = reviews.length;
        restaurant.averageRating = averageRatingFor(restaurantId);
      }
    }
    notifyListeners();
    await loadRestaurantDetails(restaurantId);
  }
}
