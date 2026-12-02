# Research: Perfil Completo del Organizador (Cédula Colombiana, Escaneo Dual y Fotos por Ambos Lados) — HU 29.1

**Feature**: `069-organizer-full-profile-id`  
**Date**: 2026-11-30  
**Spec**: [spec.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/069-organizer-full-profile-id/spec.md)

## Decisions

### Decision 1: Extender `vifutboldev.organizer_profiles` y `vifutboldev.complete_role_profile` preservando firma de 28 parámetros
- **Decision**: Crear la migración idempotente `supabase/migrations/202611300001_organizer_profile_personal_data_and_documents.sql` para añadir las 11 columnas (`first_name`, `second_name`, `first_surname`, `second_surname`, `sex`, `birth_date`, `blood_type`, `department`, `municipality`, `document_front_url`, `document_back_url`) a `vifutboldev.organizer_profiles` y actualizar `vifutboldev.complete_role_profile` (manteniendo intacta su firma actual de 28 parámetros) para persistir atómicamente estos campos cuando `p_active_role = 'organizer'` e hidratar `role_profile` desde `v_organizer_row`.
- **Rationale**: Mantiene 100% de compatibilidad hacia atrás con los roles `player`, `referee`, `coach` y `fan`, replica el patrón validado de `202611260001_coach_profile_personal_data_and_documents.sql` y permite persistencia atómica entre `user_accounts` y `organizer_profiles`.
- **Alternatives considered**: Guardar los campos personales únicamente en el JSON `role_profile` de `user_accounts`. Se descartó porque rompe el modelo relacional normalizado del esquema `organizer_profiles` y no refleja las tablas satélite por rol.

### Decision 2: Reutilizar escáner dual MLKit, captura documental y flujo de pantallas de Entrenador/Árbitro
- **Decision**: Crear `OrganizerPersonalDataScreen` (`lib/presentation/shell/tabs/organizer_personal_data_screen.dart`) y `OrganizerPersonalDataSummaryScreen` (`lib/presentation/shell/tabs/organizer_personal_data_summary_screen.dart`) siguiendo exactamente el patrón arquitectónico de `CoachPersonalDataScreen` y `CoachPersonalDataSummaryScreen`, reutilizando `MlkitColombianIdScannerService`, `IdDocumentCaptureCard`, `ColombiaLocationsCatalog` y `DocumentStorageRepository` (`player-documents` con RLS de propietario).
- **Rationale**: Garantiza paridad exacta en validación de cédula colombiana, escaneo dual (PDF417 + MRZ OCR), autocompletado, manejo de permisos en español, bloqueo `single-flight`, zoom de miniaturas en el resumen y tokens `KickPulse`.
- **Alternatives considered**: Modificar `CoachPersonalDataScreen` para parametrizar ambos roles mediante condicionales internos. Se descartó porque acoplaría campos específicos (`club_name`/`license_level` vs `organization_name`/`base_city`) y complicaría el enrutamiento y las pruebas independientes por rol.

### Decision 3: Regla estricta de completitud de perfil para `UserRole.organizer` (incluyendo edad `>= 18 años`)
- **Decision**: Actualizar `UserAccount.isProfileCompleteForActiveRole` en `lib/domain/entities/user_account.dart` para el caso `UserRole.organizer` exigiendo: teléfono, documento (`documentId`), `firstName`, `firstSurname`, `sex`, `birthDate` con `calculateAge(birthDate) >= 18`, `bloodType`, `department`, `municipality`, `organizationName`, `baseCity`, `documentFrontUrl` y `documentBackUrl` (`secondName` y `secondSurname` opcionales).
- **Rationale**: Refleja la clarificación aprobada (Opción A: mayoría de edad `>= 18 años`) y prepara la puerta única `isProfileCompleteForActiveRole` que consumirá HU 29.2.
- **Alternatives considered**: Dejar `UserRole.organizer` validando solo teléfono, documento, `organizationName` y `baseCity`. Se descartó por incumplir `FR-002` y `FR-006` de HU 29.1.

### Decision 4: Rutas Fluro dedicadas y acceso directo desde `ProfileTabView`
- **Decision**: Registrar `/profile/organizer-personal-data` y `/profile/organizer-personal-data/summary` en `AppRouter` ([app_router.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/navigation/app_router.dart)) y conectar en [profile_tab_view.dart](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/lib/presentation/shell/tabs/profile_tab_view.dart) tanto el CTA "Completar perfil" (cuando `activeRole == UserRole.organizer`) como un bloque `KickPulseCard` (`Key('profile_organizer_personal_data_tile')`) análogo al de Entrenador/Jugador/Árbitro.
- **Rationale**: Unifica la experiencia de perfil entre los roles con verificación de identidad completa evitando depender del modal genérico `CompleteProfileDialog` que no soporta escaneo ni fotos de cédula.
- **Alternatives considered**: Agregar captura de fotos dentro de `CompleteProfileDialog`. Se descartó por espacio insuficiente en pantallas móviles compactas y falta de pantalla resumen dedicada.
