import 'package:vifutbol/domain/entities/user_role.dart';

/// RBAC visibility policy governing what sections of a player's dossier
/// an observer can view.
class PlayerDossierVisibilityPolicy {
  const PlayerDossierVisibilityPolicy._();

  /// Organizer, Coach, and the player viewing their own profile can see full details.
  static bool canViewFullDossier(
    UserRole observerRole, {
    bool isSelf = false,
  }) {
    if (isSelf) return true;
    return observerRole == UserRole.organizer ||
        observerRole == UserRole.coach;
  }

  /// Sensitive identity (documentId, phone, email) is restricted to privileged roles or self.
  static bool canViewSensitiveIdentity(
    UserRole observerRole, {
    bool isSelf = false,
  }) => canViewFullDossier(observerRole, isSelf: isSelf);

  /// Private ID photos (front/back) and signed URL requests require privileged roles or self.
  static bool canViewOfficialDocuments(
    UserRole observerRole, {
    bool isSelf = false,
  }) => canViewFullDossier(observerRole, isSelf: isSelf);

  /// Only the player viewing their own profile summary can edit personal data.
  static bool canEditProfile({bool isSelf = false}) => isSelf;
}
