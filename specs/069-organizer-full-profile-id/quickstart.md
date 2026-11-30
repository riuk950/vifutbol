# Quickstart & Validation Guide: HU 29.1 (Perfil Completo del Organizador)

**Feature**: `069-organizer-full-profile-id`  
**Plan**: [plan.md](file:///Volumes/DATA/Development/FlutterProjects/vifutbol/specs/069-organizer-full-profile-id/plan.md)

## Prerequisites
- Dependencias Flutter resueltas (`flutter pub get`).
- Claves de localización regeneradas tras actualizar `lib/l10n/app_es.arb` (`flutter gen-l10n`).
- Migración `supabase/migrations/202611300001_organizer_profile_personal_data_and_documents.sql` aplicada en `supabase-db` (`vifutboldev`).

## Automated Verification Scenarios

1. **Generación l10n y análisis estático**:
   ```bash
   flutter gen-l10n && flutter analyze
   ```
   **Esperado**: `No issues found!`

2. **Pruebas unitarias de completitud de perfil de Organizador**:
   ```bash
   flutter test test/unit/organizer_profile_completeness_test.dart
   ```
   **Esperado**:
   - Retorna `true` solo con los 13 requisitos obligatorios (incluyendo edad `>= 18 años`, `organizationName`, `baseCity` y ambas fotos).
   - Permite omitir `secondName` y `secondSurname`.
   - Retorna `false` cuando falta cualquier campo obligatorio, falta cualquiera de las fotos o la edad es `< 18 años`.

3. **Pruebas de widget de formulario y pantalla resumen del Organizador**:
   ```bash
   flutter test test/widget/organizer_personal_data_screen_test.dart test/widget/organizer_personal_data_summary_screen_test.dart
   ```
   **Esperado**:
   - Navegación desde `ProfileTabView` según estado completo/incompleto.
   - Escaneo dual con autocompletado de campos, validaciones en español (incluyendo edad `< 18` y fotos faltantes), subida de ambas fotos, bloqueo `single-flight`, preservación offline y manejo de permisos denegados.
   - Pantalla resumen mostrando organización, ciudad base, vistas previas firmadas con zoom y botón Editar precargado, sin desbordamientos a `320×640` / `130%`.

4. **Suite completa de regresión**:
   ```bash
   flutter test
   ```
   **Esperado**: 100% de pruebas aprobadas.
