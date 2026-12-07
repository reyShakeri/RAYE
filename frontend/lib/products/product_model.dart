/// Data models used by RAYE's product catalogue, cart, wishlist and reviews.
///
/// The model deliberately supports both the current Flutter mock-data maps and
/// the map-based payloads that will be exchanged with the Java socket server.
class Product {
  final int id;
  final String name;
  final String brand;
  final double price;
  final double disPrice;
  final int offPercentage;
  final String category;
  double rating;
  int ratingCount;
  int sold;
  int stock;
  final String imageUrl;
  final bool isInCart;
  final bool isFavorite;
  final String description;
  final List<Review> reviews;

  /// Quantity snapshot used by cart and order entries.
  int quantity;

  Product({
    required this.id,
    required this.name,
    required this.brand,
    required this.price,
    required this.disPrice,
    required this.offPercentage,
    required this.category,
    required this.rating,
    int? ratingCount,
    required this.sold,
    required this.stock,
    required this.imageUrl,
    required this.description,
    List<Review> reviews = const <Review>[],
    this.isFavorite = false,
    this.isInCart = false,
    this.quantity = 1,
  })  : reviews = List<Review>.from(reviews),
        ratingCount = ratingCount ?? reviews.length;

  /// The discounted price is used only when a valid discount is present.
  /// Some existing mock products have disPrice = 0 while not being discounted;
  /// in that case the regular price must be used.
  /// A discount is determined by the actual prices, not by the optional
  /// percentage column. This keeps discounts visible even when an admin only
  /// updates `discount_price` in MySQL Workbench.
  bool get hasDiscount =>
      price > 0 && disPrice > 0 && disPrice < price;

  /// Calculate the displayed percentage from the actual prices so it cannot
  /// become stale when `discount_percentage` was not updated in the database.
  int get effectiveOffPercentage {
    if (!hasDiscount) return 0;
    final percentage = ((price - disPrice) / price * 100).round();
    return percentage.clamp(1, 99).toInt();
  }

  double get effectivePrice => hasDiscount ? disPrice : price;

  factory Product.fromMap(Map<String, dynamic> map) {
    final rawReviews = map['reviews'];
    final regularPrice = _asDouble(
      map['price'] ?? map['originalPrice'] ?? map['original_price'] ?? map['disPrice'],
    );
    final discountedPrice = _asDouble(
      map['disPrice'] ??
          map['discountPrice'] ??
          map['discount_price'] ??
          map['salePrice'] ??
          regularPrice,
      fallback: regularPrice,
    );

    return Product(
      id: _asInt(map['id']),
      name: _asString(map['name']),
      // `seller` and `brand` are both used by the existing UI payloads.
      brand: _asString(map['brand'] ?? map['seller']),
      price: regularPrice,
      disPrice: discountedPrice,
      offPercentage: _asInt(
        map['offPercentage'] ??
            map['discountPercentage'] ??
            map['discount_percentage'],
      ),
      category: _asString(map['category']),
      rating: _asDouble(map['rating']),
      ratingCount: map['ratingCount'] == null
          ? null
          : _asInt(map['ratingCount']),
      sold: _asInt(map['sold'] ?? map['salesCount']),
      stock: _asInt(map['stock'] ?? map['quantityInStock']),
      // `image` is the key used by the current category pages.
      imageUrl: _asString(
        map['imageUrl'] ?? map['image_url'] ?? map['image'],
      ),
      description: _asString(
        map['description'],
        fallback: 'No description available.',
      ),
      reviews: _parseReviews(rawReviews),
      isFavorite: _asBool(map['isFavorite']),
      isInCart: _asBool(map['isInCart']),
      quantity: _asInt(map['quantity'], fallback: 1),
    );
  }

  /// Converts the complete product into a JSON-encodable map.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'brand': brand,
      'price': price,
      'disPrice': disPrice,
      'offPercentage': effectiveOffPercentage,
      'category': category,
      'rating': rating,
      'ratingCount': ratingCount,
      'sold': sold,
      'stock': stock,
      'imageUrl': imageUrl,
      'description': description,
      'reviews': reviews.map((review) => review.toMap()).toList(),
      'isFavorite': isFavorite,
      'isInCart': isInCart,
      'quantity': quantity,
    };
  }

  /// Creates a new product while retaining all values that are not changed.
  Product copyWith({
    int? id,
    String? name,
    String? brand,
    double? price,
    double? disPrice,
    int? offPercentage,
    String? category,
    double? rating,
    int? ratingCount,
    int? sold,
    int? stock,
    String? imageUrl,
    bool? isInCart,
    bool? isFavorite,
    String? description,
    List<Review>? reviews,
    int? quantity,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      price: price ?? this.price,
      disPrice: disPrice ?? this.disPrice,
      offPercentage: offPercentage ?? this.offPercentage,
      category: category ?? this.category,
      rating: rating ?? this.rating,
      ratingCount: ratingCount ?? this.ratingCount,
      sold: sold ?? this.sold,
      stock: stock ?? this.stock,
      imageUrl: imageUrl ?? this.imageUrl,
      isInCart: isInCart ?? this.isInCart,
      isFavorite: isFavorite ?? this.isFavorite,
      description: description ?? this.description,
      reviews: reviews ?? this.reviews,
      quantity: quantity ?? this.quantity,
    );
  }

  static List<Review> _parseReviews(dynamic value) {
    if (value is! Iterable) return <Review>[];

    return value.map((item) {
      if (item is Review) return item;
      if (item is Map) {
        return Review.fromMap(Map<String, dynamic>.from(item));
      }
      return null;
    }).whereType<Review>().toList();
  }

  static String _asString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    return value.toString();
  }

  static int _asInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      return int.tryParse(value.trim()) ??
          double.tryParse(value.trim())?.toInt() ??
          fallback;
    }
    return fallback;
  }

  static double _asDouble(dynamic value, {double fallback = 0.0}) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) {
      return double.tryParse(value.trim().replaceAll(',', '')) ?? fallback;
    }
    return fallback;
  }

  static bool _asBool(dynamic value, {bool fallback = false}) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      switch (value.trim().toLowerCase()) {
        case 'true':
        case '1':
        case 'yes':
          return true;
        case 'false':
        case '0':
        case 'no':
          return false;
      }
    }
    return fallback;
  }
}

class Review {
  final int? id;
  final String user;
  final String comment;
  final int? rating;
  int likes;
  int dislikes;
  final String? userVote;

  Review({
    this.id,
    required this.user,
    required this.comment,
    this.rating,
    this.likes = 0,
    this.dislikes = 0,
    this.userVote,
  });

  factory Review.fromMap(Map<String, dynamic> map) {
    return Review(
      id: map['id'] == null ? null : _asInt(map['id']),
      user: _asString(
        map['user'] ?? map['username'],
        fallback: 'Anonymous',
      ),
      comment: _asString(map['comment'] ?? map['text']),
      rating: map['rating'] == null ? null : _asInt(map['rating']),
      likes: _asInt(map['likes']),
      dislikes: _asInt(map['dislikes']),
      userVote: map['userVote']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'user': user,
      'comment': comment,
      'rating': rating,
      'likes': likes,
      'dislikes': dislikes,
      'userVote': userVote,
    };
  }

  Review copyWith({
    int? id,
    String? user,
    String? comment,
    int? rating,
    int? likes,
    int? dislikes,
    String? userVote,
  }) {
    return Review(
      id: id ?? this.id,
      user: user ?? this.user,
      comment: comment ?? this.comment,
      rating: rating ?? this.rating,
      likes: likes ?? this.likes,
      dislikes: dislikes ?? this.dislikes,
      userVote: userVote ?? this.userVote,
    );
  }

  static String _asString(dynamic value, {String fallback = ''}) {
    if (value == null) return fallback;
    return value.toString();
  }

  static int _asInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) {
      return int.tryParse(value.trim()) ??
          double.tryParse(value.trim())?.toInt() ??
          fallback;
    }
    return fallback;
  }
}
