class Topic {
  final String topicId;
  final String topicName;
  final bool isUnlocked;
  final int order;

  Topic({
    required this.topicId,
    required this.topicName,
    this.isUnlocked = false,
    required this.order,
  });

  Map<String, dynamic> toMap() {
    return {
      'topicId': topicId,
      'topicName': topicName,
      'isUnlocked': isUnlocked,
      'order': order,
    };
  }

  factory Topic.fromMap(String topicId, Map<String, dynamic> map) {
    return Topic(
      topicId: topicId,
      topicName: map['topicName'] ?? '',
      isUnlocked: map['isUnlocked'] ?? false,
      order: map['order'] ?? 0,
    );
  }
}

