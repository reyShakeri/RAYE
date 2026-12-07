import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../helper/error_message.dart';
import '../../../pages/Cart/cart_provider.dart';
import '../../../pages/profile/next_purchase_provider.dart';
import '../../../pages/profile/wishlist_provider.dart';
import '../../../pages/Auth/auth_provider.dart';
import '../../../products/inventory_provider.dart';
import '../../../products/product_engagement_provider.dart';
import '../../../products/product_model.dart';
import '../../../products/product_catalog_provider.dart';

class ProductDetailsPage extends StatefulWidget {
  const ProductDetailsPage({
    super.key,
    required this.product,
  });

  final Product product;

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  final TextEditingController _reviewController = TextEditingController();
  final TextEditingController _questionController = TextEditingController();
  Product? _serverProduct;
  int _quantity = 1;
  int _selectedRating = 5;
  bool _isSubmittingReview = false;
  bool _isSubmittingQuestion = false;
  String _reviewSort = 'Newest';

  Product get _product => _serverProduct ?? widget.product;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProductEngagementProvider>().seedFallbackReviews(
            widget.product.id,
            widget.product.reviews,
          );
      _loadServerProduct();
    });
  }

  Future<void> _loadServerProduct() async {
    final catalog = context.read<ProductCatalogProvider>();
    final engagement = context.read<ProductEngagementProvider>();
    final auth = context.read<AuthProvider>();
    final token = auth.sessionToken;

    final product = await catalog.fetchProductDetails(widget.product.id);
    if (!mounted) return;
    if (product != null) setState(() => _serverProduct = product);

    try {
      await engagement.loadReviews(
        productId: widget.product.id,
        token: token,
        sort: _reviewSortApi,
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          rayeErrorMessage(
            error,
            fallback: 'Could not load reviews. Please try again.',
          ),
        );
      }
    }

    try {
      await engagement.loadQuestions(widget.product.id);
    } catch (error) {
      if (mounted) {
        _showMessage(
          rayeErrorMessage(
            error,
            fallback: 'Could not load product questions. Please try again.',
          ),
        );
      }
    }

    if (token != null && mounted) {
      try {
        await engagement.loadRestockStatus(
          productId: widget.product.id,
          token: token,
        );
        final notifications = await engagement.checkRestockNotifications(
          token: token,
        );
        for (final notification in notifications) {
          if (notification['productId'].toString() == widget.product.id.toString() &&
              mounted) {
            _showMessage(
              '${notification['productName'] ?? _product.name} is back in stock!',
            );
          }
        }
      } catch (error) {
        if (mounted) {
          _showMessage(
            rayeErrorMessage(
              error,
              fallback: 'Could not check restock alerts. Please try again.',
            ),
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _reviewController.dispose();
    _questionController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addReview() async {
    final comment = _reviewController.text.trim();
    if (comment.isEmpty) {
      _showMessage('Write a review before submitting.');
      return;
    }
    final token = context.read<AuthProvider>().sessionToken;
    if (token == null) {
      _showMessage('Please sign in to submit a review.');
      return;
    }

    setState(() => _isSubmittingReview = true);
    try {
      await context.read<ProductEngagementProvider>().addReview(
            productId: _product.id,
            comment: comment,
            rating: _selectedRating,
            token: token,
          );
      final updatedProduct = await context
          .read<ProductCatalogProvider>()
          .fetchProductDetails(_product.id);
      if (!mounted) return;
      if (updatedProduct != null) setState(() => _serverProduct = updatedProduct);
      setState(() => _selectedRating = 5);
      _reviewController.clear();
      FocusScope.of(context).unfocus();
      _showMessage('Your review has been saved.');
    } catch (error) {
      if (mounted) {
        _showMessage(
          rayeErrorMessage(
            error,
            fallback: 'Could not submit your review. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmittingReview = false);
    }
  }

  Future<void> _addToCart() async {
    final availableStock = context
        .read<InventoryProvider>()
        .stockFor(_product.id, fallback: _product.stock);
    if (availableStock <= 0) {
      _showMessage('This product is out of stock.');
      return;
    }

    final added = await context.read<CartProvider>().addToCart(
          _product.copyWith(quantity: _quantity),
          availableStock: availableStock,
        );
    if (!mounted) return;
    _showMessage(
      added
          ? '${_product.name} (x$_quantity) added to cart.'
          : context.read<CartProvider>().lastError ??
              'The available stock limit has been reached.',
    );
  }

  void _toggleWishlist(bool isFavorite) {
    final wishlist = context.read<WishlistProvider>();
    if (isFavorite) {
      wishlist.removeById(_product.id);
      _showMessage('${_product.name} removed from wishlist.');
    } else {
      wishlist.addToWishlist(_product);
      _showMessage('${_product.name} added to wishlist.');
    }
  }

  void _saveForLater() {
    final added = context.read<NextPurchaseProvider>().add(_product);
    _showMessage(
      added
          ? '${_product.name} saved for later.'
          : '${_product.name} is already in Save for Later.',
    );
  }

  String get _reviewSortApi {
    switch (_reviewSort) {
      case 'Most Helpful':
        return 'most_liked';
      case 'Most Disliked':
        return 'most_disliked';
      case 'Highest Rating':
        return 'highest_rating';
      default:
        return 'newest';
    }
  }

  List<Review> _visibleReviews(List<Review> source) {
    final reviews = List<Review>.from(source);
    switch (_reviewSort) {
      case 'Most Helpful':
        reviews.sort((a, b) => b.likes.compareTo(a.likes));
        break;
      case 'Most Disliked':
        reviews.sort((a, b) => b.dislikes.compareTo(a.dislikes));
        break;
      case 'Highest Rating':
        reviews.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
        break;
    }
    return reviews;
  }

  Future<void> _askQuestion() async {
    final question = _questionController.text.trim();
    if (question.isEmpty) {
      _showMessage('Write your question before submitting.');
      return;
    }
    final token = context.read<AuthProvider>().sessionToken;
    if (token == null) {
      _showMessage('Please sign in to ask a question.');
      return;
    }

    setState(() => _isSubmittingQuestion = true);
    try {
      await context.read<ProductEngagementProvider>().askQuestion(
            productId: _product.id,
            question: question,
            token: token,
          );
      if (!mounted) return;
      _questionController.clear();
      FocusScope.of(context).unfocus();
      _showMessage('Your question has been sent to RAYE support.');
    } catch (error) {
      if (mounted) {
        _showMessage(
          rayeErrorMessage(
            error,
            fallback: 'Could not submit your question. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmittingQuestion = false);
    }
  }

  Future<void> _toggleReviewVote(Review review, int vote) async {
    final token = context.read<AuthProvider>().sessionToken;
    if (token == null) {
      _showMessage('Please sign in to vote on reviews.');
      return;
    }
    if (review.id == null) return;

    try {
      await context.read<ProductEngagementProvider>().voteReview(
            productId: _product.id,
            reviewId: review.id!,
            vote: vote == 1 ? 'LIKE' : 'DISLIKE',
            currentVote: review.userVote,
            token: token,
            sort: _reviewSortApi,
          );
    } catch (error) {
      if (mounted) {
        _showMessage(
          rayeErrorMessage(
            error,
            fallback: 'Could not save your vote. Please try again.',
          ),
        );
      }
    }
  }

  Future<void> _toggleRestockAlert(bool isSubscribed) async {
    final token = context.read<AuthProvider>().sessionToken;
    if (token == null) {
      _showMessage('Please sign in to request a restock alert.');
      return;
    }
    final alerts = context.read<ProductEngagementProvider>();
    try {
      if (isSubscribed) {
        await alerts.unsubscribeRestock(productId: _product.id, token: token);
        _showMessage('Restock alert removed.');
      } else {
        await alerts.subscribeRestock(productId: _product.id, token: token);
        _showMessage('Restock alert enabled.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          rayeErrorMessage(
            error,
            fallback: 'Could not update the restock alert. Please try again.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFavorite = context.select<WishlistProvider, bool>(
      (provider) => provider.containsProduct(_product.id),
    );
    final availableStock = context.select<InventoryProvider, int>(
      (provider) => provider.stockFor(_product.id, fallback: _product.stock),
    );
    final engagement = context.watch<ProductEngagementProvider>();
    final isRestockSubscribed = engagement.isRestockSubscribed(_product.id);
    final reviews = engagement.reviewsFor(_product.id);
    final questions = engagement.questionsFor(_product.id);

    return Scaffold(
      appBar: AppBar(title: const Text('Product Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Image.asset(
                _product.imageUrl,
                height: 220,
                cacheHeight: 660,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Container(
                  height: 220,
                  width: double.infinity,
                  alignment: Alignment.center,
                  color: Colors.black12,
                  child: const Icon(
                    Icons.image_not_supported_outlined,
                    size: 48,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _product.name,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Seller: ${_product.brand}',
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  '\$${_product.effectivePrice.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_product.hasDiscount) ...[
                  Text(
                    '\$${_product.price.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.grey,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  Text(
                    '${_product.effectiveOffPercentage}% OFF',
                    style: const TextStyle(color: Colors.green),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Rating: ${_product.rating.toStringAsFixed(1)} (${_product.ratingCount})',
                    ),
                    const Icon(Icons.star, color: Colors.amber, size: 20),
                  ],
                ),
                Text('Sold: ${_product.sold}'),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              availableStock > 0
                  ? 'Stock: $availableStock units'
                  : 'Out of stock',
              style: TextStyle(
                fontSize: 16,
                color: availableStock > 0 ? Colors.green : Colors.red,
              ),
            ),
            if (availableStock <= 0) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _toggleRestockAlert(isRestockSubscribed),
                icon: Icon(
                  isRestockSubscribed
                      ? Icons.notifications_off_outlined
                      : Icons.notifications_active_outlined,
                ),
                label: Text(
                  isRestockSubscribed
                      ? 'Cancel restock alert'
                      : 'Notify me when available',
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Product Description:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(_product.description, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Decrease quantity',
                      onPressed: _quantity > 1
                          ? () => setState(() => _quantity--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '$_quantity',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Increase quantity',
                      onPressed: availableStock > _quantity
                          ? () => setState(() => _quantity++)
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: availableStock > 0 ? () => _addToCart() : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(Icons.shopping_cart_outlined),
                  label: const Text('Add to Cart'),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: _saveForLater,
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: const Text('Save for later'),
                  ),
                  IconButton(
                    tooltip: isFavorite
                        ? 'Remove from wishlist'
                        : 'Add to wishlist',
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: Colors.red,
                    ),
                    onPressed: () => _toggleWishlist(isFavorite),
                  ),
                ],
              ),
            ),
            const Divider(),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'User Reviews',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh reviews',
                  onPressed: engagement.isLoadingReviews(_product.id)
                      ? null
                      : () => engagement.loadReviews(
                            productId: _product.id,
                            token: context.read<AuthProvider>().sessionToken,
                            sort: _reviewSortApi,
                          ).catchError((Object error) {
                            if (mounted) {
                              _showMessage('Could not refresh reviews. Please try again.');
                            }
                          }),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (reviews.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: DropdownButton<String>(
                  value: _reviewSort,
                  items: const [
                    DropdownMenuItem(value: 'Newest', child: Text('Newest')),
                    DropdownMenuItem(
                      value: 'Most Helpful',
                      child: Text('Most Helpful'),
                    ),
                    DropdownMenuItem(
                      value: 'Most Disliked',
                      child: Text('Most Disliked'),
                    ),
                    DropdownMenuItem(
                      value: 'Highest Rating',
                      child: Text('Highest Rating'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _reviewSort = value);
                      final token = context.read<AuthProvider>().sessionToken;
                      context.read<ProductEngagementProvider>().loadReviews(
                            productId: _product.id,
                            token: token,
                            sort: switch (value) {
                              'Most Helpful' => 'most_liked',
                              'Most Disliked' => 'most_disliked',
                              'Highest Rating' => 'highest_rating',
                              _ => 'newest',
                            },
                          ).catchError((Object error) {
                        if (mounted) _showMessage('Could not sort reviews. Please try again.');
                      });
                    }
                  },
                ),
              ),
            if (engagement.isLoadingReviews(_product.id))
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (reviews.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No reviews yet.'),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _visibleReviews(reviews).length,
                itemBuilder: (context, index) {
                  final review = _visibleReviews(reviews)[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            review.user,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (review.rating != null) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: List<Widget>.generate(
                                5,
                                (starIndex) => Icon(
                                  starIndex < review.rating!
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: Colors.amber,
                                  size: 15,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(review.comment),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Like review',
                                color: review.userVote == 'LIKE'
                                    ? Colors.green
                                    : null,
                                icon: const Icon(
                                  Icons.thumb_up_outlined,
                                  size: 18,
                                ),
                                onPressed: review.id == null
                                    ? null
                                    : () => _toggleReviewVote(review, 1),
                              ),
                              Text('${review.likes}'),
                              const SizedBox(width: 12),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Dislike review',
                                color: review.userVote == 'DISLIKE'
                                    ? Colors.red
                                    : null,
                                icon: const Icon(
                                  Icons.thumb_down_outlined,
                                  size: 18,
                                ),
                                onPressed: review.id == null
                                    ? null
                                    : () => _toggleReviewVote(review, -1),
                              ),
                              Text('${review.dislikes}'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 20),
            const Divider(),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Questions & Answers',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh questions and answers',
                  onPressed: engagement.isLoadingQuestions(_product.id)
                      ? null
                      : () => engagement.loadQuestions(_product.id).catchError(
                            (Object error) {
                              if (mounted) {
                                _showMessage('Could not refresh questions: $error');
                              }
                            },
                          ),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _questionController,
              minLines: 1,
              maxLines: 3,
              maxLength: 400,
              decoration: const InputDecoration(
                labelText: 'Ask a question about this product',
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isSubmittingQuestion ? null : _askQuestion,
                icon: _isSubmittingQuestion
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.question_answer_outlined),
                label: const Text('Submit Question'),
              ),
            ),
            if (engagement.isLoadingQuestions(_product.id))
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (questions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No questions yet.'),
              )
            else
              ...questions.map(
                (item) => Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.user,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(item.question),
                        const SizedBox(height: 8),
                        Text(
                          item.hasAnswer
                              ? 'RAYE Support: ${item.answer}'
                              : 'Awaiting an admin response',
                          style: TextStyle(
                            color: item.hasAnswer ? Colors.green : Colors.grey,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const Divider(),
            const Text(
              'Your Rating',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Row(
              children: List<Widget>.generate(5, (index) {
                final rating = index + 1;
                return IconButton(
                  tooltip: '$rating star${rating == 1 ? '' : 's'}',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _selectedRating = rating),
                  icon: Icon(
                    rating <= _selectedRating ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                  ),
                );
              }),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _selectedRating = 0),
                child: Text(
                  _selectedRating == 0
                      ? 'No rating selected (0)'
                      : 'Submit without a rating (0)',
                ),
              ),
            ),
            TextField(
              controller: _reviewController,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Add a Review',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSubmittingReview ? null : _addReview,
                child: const Text('Submit Review'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
