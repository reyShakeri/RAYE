class ProductQuestion {
  const ProductQuestion({
    required this.id,
    required this.productId,
    required this.user,
    required this.question,
    required this.createdAt,
    this.answer,
    this.answeredAt,
  });

  final String id;
  final int productId;
  final String user;
  final String question;
  final DateTime createdAt;
  final String? answer;
  final DateTime? answeredAt;

  bool get hasAnswer => answer != null && answer!.trim().isNotEmpty;

  factory ProductQuestion.fromMap(Map<String, dynamic> map) {
    return ProductQuestion(
      id: map['id']?.toString() ?? '',
      productId: _asInt(map['productId']),
      user: map['user']?.toString() ?? 'RAYE User',
      question: map['question']?.toString() ?? '',
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      answer: map['answer']?.toString(),
      answeredAt: DateTime.tryParse(map['answeredAt']?.toString() ?? ''),
    );
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  ProductQuestion copyWith({String? answer, DateTime? answeredAt}) {
    return ProductQuestion(
      id: id,
      productId: productId,
      user: user,
      question: question,
      createdAt: createdAt,
      answer: answer ?? this.answer,
      answeredAt: answeredAt ?? this.answeredAt,
    );
  }
}
