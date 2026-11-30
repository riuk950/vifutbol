import 'package:flutter_test/flutter_test.dart';
import 'package:vifutbol/domain/entities/role_profile_data.dart';
import 'package:vifutbol/domain/entities/user_account.dart';
import 'package:vifutbol/domain/entities/user_role.dart';

void main() {
  RoleProfileData buildCompleteOrganizerProfile({
    DateTime? birthDate,
    String? secondName = 'Andrés',
    String? secondSurname = 'Gómez',
    String? firstName = 'Carlos',
    String? firstSurname = 'Martínez',
    String? sex = 'M',
    String? bloodType = 'O+',
    String? department = 'Antioquia',
    String? municipality = 'Medellín',
    String? organizationName = 'Liga Metropolitana de Fútbol',
    String? baseCity = 'Medellín',
    String? documentFrontUrl = 'organizer/front.jpg',
    String? documentBackUrl = 'organizer/back.jpg',
  }) {
    return RoleProfileData(
      firstName: firstName,
      secondName: secondName,
      firstSurname: firstSurname,
      secondSurname: secondSurname,
      sex: sex,
      birthDate: birthDate ?? DateTime(1990, 5, 14),
      bloodType: bloodType,
      department: department,
      municipality: municipality,
      organizationName: organizationName,
      baseCity: baseCity,
      documentFrontUrl: documentFrontUrl,
      documentBackUrl: documentBackUrl,
    );
  }

  UserAccount buildOrganizerAccount({
    String? phone = '3001234567',
    String? documentId = '1020304050',
    RoleProfileData? roleProfile,
  }) {
    return UserAccount(
      id: 'org-1',
      fullName: 'Carlos Martínez',
      email: 'organizer@vifutbol.com',
      activeRole: UserRole.organizer,
      phone: phone,
      documentId: documentId,
      roleProfile: roleProfile,
    );
  }

  group('UserAccount.isProfileCompleteForActiveRole (UserRole.organizer)', () {
    test('returns true when all 13 required fields and both ID photos are present', () {
      final account = buildOrganizerAccount(
        roleProfile: buildCompleteOrganizerProfile(),
      );
      expect(account.isProfileCompleteForActiveRole, isTrue);
    });

    test('returns true when optional secondName and secondSurname are omitted', () {
      final account = buildOrganizerAccount(
        roleProfile: buildCompleteOrganizerProfile(
          secondName: null,
          secondSurname: '',
        ),
      );
      expect(account.isProfileCompleteForActiveRole, isTrue);
    });

    test('returns true on exact 18th birthday', () {
      final now = DateTime.now();
      final exactEighteen = DateTime(now.year - 18, now.month, now.day);
      final account = buildOrganizerAccount(
        roleProfile: buildCompleteOrganizerProfile(birthDate: exactEighteen),
      );
      expect(account.isProfileCompleteForActiveRole, isTrue);
    });

    test('returns false when organizer is under 18 years old', () {
      final now = DateTime.now();
      final minorBirthDate = DateTime(now.year - 17, now.month, now.day);
      final account = buildOrganizerAccount(
        roleProfile: buildCompleteOrganizerProfile(birthDate: minorBirthDate),
      );
      expect(account.isProfileCompleteForActiveRole, isFalse);
    });

    test('returns false for legacy partial organizer with only organizationName and baseCity', () {
      final account = buildOrganizerAccount(
        roleProfile: const RoleProfileData(
          organizationName: 'Liga Norte',
          baseCity: 'Barranquilla',
        ),
      );
      expect(account.isProfileCompleteForActiveRole, isFalse);
    });

    test('returns false when front or back ID document URL is missing', () {
      final missingFront = buildOrganizerAccount(
        roleProfile: buildCompleteOrganizerProfile(documentFrontUrl: ''),
      );
      final missingBack = buildOrganizerAccount(
        roleProfile: buildCompleteOrganizerProfile(documentBackUrl: null),
      );
      expect(missingFront.isProfileCompleteForActiveRole, isFalse);
      expect(missingBack.isProfileCompleteForActiveRole, isFalse);
    });

    test('returns false when organizationName, baseCity, phone, documentId, or any mandatory ID/location field is missing', () {
      expect(
        buildOrganizerAccount(
          phone: '   ',
          roleProfile: buildCompleteOrganizerProfile(),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          documentId: null,
          roleProfile: buildCompleteOrganizerProfile(),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          roleProfile: buildCompleteOrganizerProfile(organizationName: ''),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          roleProfile: buildCompleteOrganizerProfile(baseCity: null),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          roleProfile: buildCompleteOrganizerProfile(firstName: ''),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          roleProfile: buildCompleteOrganizerProfile(firstSurname: ''),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          roleProfile: buildCompleteOrganizerProfile(sex: null),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          roleProfile: buildCompleteOrganizerProfile(bloodType: ''),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          roleProfile: buildCompleteOrganizerProfile(department: null),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
      expect(
        buildOrganizerAccount(
          roleProfile: buildCompleteOrganizerProfile(municipality: ''),
        ).isProfileCompleteForActiveRole,
        isFalse,
      );
    });
  });

  group('RoleProfileData organizer JSON roundtrip', () {
    test('serializes and deserializes organizer identity, location, organization, and ID fields', () {
      final original = buildCompleteOrganizerProfile();
      final roundtrip = RoleProfileData.fromJson(original.toJson());
      expect(roundtrip, equals(original));
    });
  });
}
