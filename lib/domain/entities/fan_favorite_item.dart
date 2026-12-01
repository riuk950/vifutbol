/// Sports entities that an authenticated fan can follow in Favoritos.
enum FanFavoriteTargetType {
  competition,
  team,
  player;

  String get code => name;

  static FanFavoriteTargetType fromCode(String? raw) {
    switch (raw) {
      case 'team':
        return FanFavoriteTargetType.team;
      case 'player':
        return FanFavoriteTargetType.player;
      default:
        return FanFavoriteTargetType.competition;
    }
  }
}

/// Polymorphic followed entity (competition or player) owned by an authenticated fan.
class FanFavoriteItem {
  const FanFavoriteItem({
    this.id,
    required this.userId,
    required this.targetType,
    required this.targetId,
    required this.targetName,
    this.targetSubtitle,
    this.targetAvatarUrl,
    required this.createdAt,
    required this.updatedAt,
  });

  final String? id;
  final String userId;
  final FanFavoriteTargetType targetType;
  final String targetId;
  final String targetName;
  final String? targetSubtitle;
  final String? targetAvatarUrl;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Canonical deduplication key matching unique `(userId, targetType, targetId)`.
  String get compositeKey => '${targetType.code}:$targetId';

  FanFavoriteItem copyWith({
    String? id,
    String? userId,
    FanFavoriteTargetType? targetType,
    String? targetId,
    String? targetName,
    String? targetSubtitle,
    String? targetAvatarUrl,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return FanFavoriteItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      targetName: targetName ?? this.targetName,
      targetSubtitle: targetSubtitle ?? this.targetSubtitle,
      targetAvatarUrl: targetAvatarUrl ?? this.targetAvatarUrl,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'userId': userId,
      'targetType': targetType.code,
      'targetId': targetId,
      'targetName': targetName,
      if (targetSubtitle != null) 'targetSubtitle': targetSubtitle,
      if (targetAvatarUrl != null) 'targetAvatarUrl': targetAvatarUrl,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory FanFavoriteItem.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final createdRaw = json['createdAt'] as String?;
    final updatedRaw = json['updatedAt'] as String?;
    return FanFavoriteItem(
      id: json['id'] as String?,
      userId: (json['userId'] as String? ?? '').trim(),
      targetType: FanFavoriteTargetType.fromCode(json['targetType'] as String?),
      targetId: (json['targetId'] as String? ?? '').trim(),
      targetName: (json['targetName'] as String? ?? '').trim(),
      targetSubtitle: (json['targetSubtitle'] as String?)?.trim(),
      targetAvatarUrl: (json['targetAvatarUrl'] as String?)?.trim(),
      createdAt: createdRaw != null
          ? DateTime.parse(createdRaw).toLocal()
          : now,
      updatedAt: updatedRaw != null
          ? DateTime.parse(updatedRaw).toLocal()
          : now,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FanFavoriteItem &&
          runtimeType == other.runtimeType &&
          userId == other.userId &&
          targetType == other.targetType &&
          targetId == other.targetId &&
          targetName == other.targetName &&
          targetSubtitle == other.targetSubtitle &&
          targetAvatarUrl == other.targetAvatarUrl;

  @override
  int get hashCode => Object.hash(
    userId,
    targetType,
    targetId,
    targetName,
    targetSubtitle,
    targetAvatarUrl,
  );
}
