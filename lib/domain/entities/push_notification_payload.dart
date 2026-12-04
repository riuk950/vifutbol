import 'package:vifutbol/domain/entities/match_alert_type.dart';
import 'package:vifutbol/domain/entities/match_live_alert.dart';

/// Canonical target categories supported by ViFutbol push notifications.
enum PushNotificationTargetType {
  refereeMatchAssigned,
  matchDetail,
  competitionDetail,
  newsFeed,
  teamRequests,
  alertsTray,
  unknown;

  /// Whether opening this target requires an authenticated active session.
  bool get isPrivateResource =>
      this == refereeMatchAssigned || this == teamRequests;

  static PushNotificationTargetType fromRaw(String? rawType) {
    final normalized = (rawType ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'referee_match_assigned':
      case 'refereematchassigned':
        return PushNotificationTargetType.refereeMatchAssigned;
      case 'match_upcoming':
      case 'match_started':
      case 'goal_scored':
      case 'match_ended':
      case 'match_detail':
      case 'matchdetail':
        return PushNotificationTargetType.matchDetail;
      case 'competition_update':
      case 'competition_detail':
      case 'competitiondetail':
        return PushNotificationTargetType.competitionDetail;
      case 'news_published':
      case 'news_feed':
      case 'newsfeed':
        return PushNotificationTargetType.newsFeed;
      case 'team_request':
      case 'team_requests':
      case 'teamrequests':
        return PushNotificationTargetType.teamRequests;
      case 'alerts_tray':
      case 'alertstray':
        return PushNotificationTargetType.alertsTray;
      default:
        return PushNotificationTargetType.unknown;
    }
  }
}

/// Pure domain representation of an incoming push notification payload.
class PushNotificationPayload {
  final String eventId;
  final PushNotificationTargetType targetType;
  final String title;
  final String body;
  final String? matchId;
  final String? tournamentId;
  final String? newsId;
  final String? teamId;
  final String? recipientUserId;
  final String rawType;
  final DateTime receivedAt;
  final bool resourceExists;

  const PushNotificationPayload({
    required this.eventId,
    required this.targetType,
    required this.title,
    required this.body,
    this.matchId,
    this.tournamentId,
    this.newsId,
    this.teamId,
    this.recipientUserId,
    this.rawType = '',
    required this.receivedAt,
    this.resourceExists = true,
  });

  bool get isPrivateResource => targetType.isPrivateResource;

  factory PushNotificationPayload.fromDataMap(
    Map<String, dynamic> data, {
    String? messageId,
    String? notificationTitle,
    String? notificationBody,
    DateTime? now,
  }) {
    String? nonEmpty(dynamic value) {
      final s = value?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    final resolvedNow = now ?? DateTime.now().toUtc();
    final rawType = nonEmpty(data['type']) ?? '';
    final targetType = PushNotificationTargetType.fromRaw(rawType);
    final rawEventId =
        nonEmpty(data['event_id']) ??
        nonEmpty(messageId) ??
        'push-${targetType.name}-${resolvedNow.millisecondsSinceEpoch}';
    final resolvedTitle =
        nonEmpty(notificationTitle) ??
        nonEmpty(data['title']) ??
        'ViFutbol';
    final resolvedBody =
        nonEmpty(notificationBody) ??
        nonEmpty(data['body']) ??
        '';
    final timestampRaw = nonEmpty(data['timestamp']);
    final parsedTimestamp = timestampRaw != null
        ? (DateTime.tryParse(timestampRaw)?.toUtc() ?? resolvedNow)
        : resolvedNow;
    final resourceExistsRaw = nonEmpty(data['resource_exists'])?.toLowerCase();
    final resourceExists =
        resourceExistsRaw != 'false' && resourceExistsRaw != '0';

    return PushNotificationPayload(
      eventId: rawEventId,
      targetType: targetType,
      title: resolvedTitle,
      body: resolvedBody,
      matchId: nonEmpty(data['match_id']),
      tournamentId: nonEmpty(data['tournament_id']),
      newsId: nonEmpty(data['news_id']),
      teamId: nonEmpty(data['team_id']),
      recipientUserId: nonEmpty(data['recipient_user_id']),
      rawType: rawType,
      receivedAt: parsedTimestamp,
      resourceExists: resourceExists,
    );
  }

  /// Maps this push payload into a [MatchLiveAlert] for internal tray sync and
  /// event-level deduplication.
  MatchLiveAlert toMatchLiveAlert() {
    final safeMatchId = (matchId != null && matchId!.trim().isNotEmpty)
        ? matchId!.trim()
        : 'push-match';
    final safeTournamentId =
        (tournamentId != null && tournamentId!.trim().isNotEmpty)
        ? tournamentId!.trim()
        : 'push-general';

    return MatchLiveAlert(
      id: eventId,
      matchId: safeMatchId,
      tournamentId: safeTournamentId,
      type: _resolveAlertType(),
      title: title,
      message: body,
      timestamp: receivedAt,
      isRead: false,
      recipientUserId: recipientUserId,
    );
  }

  MatchAlertType _resolveAlertType() {
    switch (rawType.trim().toLowerCase()) {
      case 'referee_match_assigned':
        return MatchAlertType.refereeMatchAssigned;
      case 'match_started':
        return MatchAlertType.matchStarted;
      case 'goal_scored':
        return MatchAlertType.goalScored;
      case 'match_ended':
        return MatchAlertType.matchEnded;
      case 'news_published':
        return MatchAlertType.newsPublished;
      default:
        return targetType == PushNotificationTargetType.refereeMatchAssigned
            ? MatchAlertType.refereeMatchAssigned
            : targetType == PushNotificationTargetType.newsFeed
            ? MatchAlertType.newsPublished
            : MatchAlertType.matchUpcoming;
    }
  }
}
