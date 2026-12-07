import 'dart:async';

import 'package:flutter/foundation.dart';

import '../common/helper/error_message.dart';
import '../services/raye_socket_client.dart';
import 'product_model.dart';
import 'product_question_model.dart';

/// Server-backed product engagement: reviews, votes, Q&A and restock alerts.
/// The session token is supplied by AuthProvider for every authenticated call.
class ProductEngagementProvider extends ChangeNotifier {
  ProductEngagementProvider({RayeSocketClient? client})
      : _client = client ?? RayeSocketClient();

  final RayeSocketClient _client;
  final Map<int, List<Review>> _reviewsByProduct = <int, List<Review>>{};
  final Map<int, List<ProductQuestion>> _questionsByProduct =
      <int, List<ProductQuestion>>{};
  final Set<int> _restockSubscriptions = <int>{};
  final Set<int> _loadingReviews = <int>{};
  final Set<int> _loadingQuestions = <int>{};
  String? _lastError;

  String? get lastError => _lastError;

  List<Review> reviewsFor(int productId) =>
      List<Review>.unmodifiable(_reviewsByProduct[productId] ?? const []);

  List<ProductQuestion> questionsFor(int productId) =>
      List<ProductQuestion>.unmodifiable(
        _questionsByProduct[productId] ?? const [],
      );

  bool isLoadingReviews(int productId) => _loadingReviews.contains(productId);
  bool isLoadingQuestions(int productId) =>
      _loadingQuestions.contains(productId);
  bool isRestockSubscribed(int productId) =>
      _restockSubscriptions.contains(productId);

  /// Keeps the original sample reviews visible if the Java server is offline.
  void seedFallbackReviews(int productId, List<Review> reviews) {
    if (_reviewsByProduct.containsKey(productId) || reviews.isEmpty) return;
    _reviewsByProduct[productId] = List<Review>.from(reviews);
    notifyListeners();
  }

  Future<void> loadReviews({
    required int productId,
    required String? token,
    String sort = 'newest',
  }) async {
    _loadingReviews.add(productId);
    _lastError = null;
    notifyListeners();
    try {
      final data = await _client.request(
        'reviews.list',
        token: token,
        payload: <String, dynamic>{'productId': productId, 'sort': sort},
      );
      _reviewsByProduct[productId] = _parseList(data)
          .map(Review.fromMap)
          .toList(growable: false);
    } catch (error) {
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not load product information. Please try again.',
      );
      rethrow;
    } finally {
      _loadingReviews.remove(productId);
      notifyListeners();
    }
  }

  Future<void> addReview({
    required int productId,
    required String comment,
    required int rating,
    required String token,
  }) async {
    await _client.request(
      'reviews.add',
      token: token,
      payload: <String, dynamic>{
        'productId': productId,
        'comment': comment.trim(),
        'rating': rating,
      },
    );
    await loadReviews(productId: productId, token: token);
  }

  Future<void> voteReview({
    required int productId,
    required int reviewId,
    required String vote,
    required String? currentVote,
    required String token,
    String sort = 'newest',
  }) async {
    final normalizedVote = vote.toUpperCase();
    final requestVote = currentVote == normalizedVote ? 'NONE' : normalizedVote;
    await _client.request(
      'reviews.vote',
      token: token,
      payload: <String, dynamic>{
        'reviewId': reviewId,
        'vote': requestVote,
      },
    );
    await loadReviews(productId: productId, token: token, sort: sort);
  }

  Future<void> loadQuestions(int productId) async {
    _loadingQuestions.add(productId);
    _lastError = null;
    notifyListeners();
    try {
      final data = await _client.request(
        'questions.list',
        payload: <String, dynamic>{'productId': productId},
      );
      _questionsByProduct[productId] = _parseList(data)
          .map(ProductQuestion.fromMap)
          .toList(growable: false);
    } catch (error) {
      _lastError = rayeErrorMessage(
        error,
        fallback: 'Could not load product information. Please try again.',
      );
      rethrow;
    } finally {
      _loadingQuestions.remove(productId);
      notifyListeners();
    }
  }

  Future<void> askQuestion({
    required int productId,
    required String question,
    required String token,
  }) async {
    await _client.request(
      'questions.ask',
      token: token,
      payload: <String, dynamic>{
        'productId': productId,
        'question': question.trim(),
      },
    );
    await loadQuestions(productId);
  }

  Future<bool> loadRestockStatus({
    required int productId,
    required String token,
  }) async {
    final data = await _client.request(
      'restock.status',
      token: token,
      payload: <String, dynamic>{'productId': productId},
    );
    final subscribed = data is Map && data['subscribed'] == true;
    if (subscribed) {
      _restockSubscriptions.add(productId);
    } else {
      _restockSubscriptions.remove(productId);
    }
    notifyListeners();
    return subscribed;
  }

  Future<void> subscribeRestock({
    required int productId,
    required String token,
  }) async {
    await _client.request(
      'restock.subscribe',
      token: token,
      payload: <String, dynamic>{'productId': productId},
    );
    _restockSubscriptions.add(productId);
    notifyListeners();
  }

  Future<void> unsubscribeRestock({
    required int productId,
    required String token,
  }) async {
    await _client.request(
      'restock.unsubscribe',
      token: token,
      payload: <String, dynamic>{'productId': productId},
    );
    _restockSubscriptions.remove(productId);
    notifyListeners();
  }

  /// Returns alerts that became available since the user's previous poll.
  /// The server marks returned alerts as delivered to avoid duplicate notices.
  Future<List<Map<String, dynamic>>> checkRestockNotifications({
    required String token,
  }) async {
    final data = await _client.request(
      'restock.notifications',
      token: token,
    );
    return _parseList(data);
  }

  void clearSessionState() {
    _restockSubscriptions.clear();
    _reviewsByProduct.clear();
    _questionsByProduct.clear();
    _lastError = null;
    notifyListeners();
  }

  static List<Map<String, dynamic>> _parseList(dynamic data) {
    if (data is! Iterable) return <Map<String, dynamic>>[];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  @override
  void dispose() {
    unawaited(_client.close());
    super.dispose();
  }
}
