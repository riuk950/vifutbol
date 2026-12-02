# Implementation Plan: Actualización de Permisos del Rol Organizador (Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta)

**Branch**: `073-organizer-rbac-referee-exclusivity` | **Date**: 2026-12-01 | **Spec**: [`spec.md`](spec.md)  
**Input**: Feature specification from `/specs/073-organizer-rbac-referee-exclusivity/spec.md`

## Summary

Revocar al rol `Organizador` las capacidades arbitrales de registrar eventos en vivo de partido (`recordMatchEvents`) y firmar/cerrar actas oficiales (`closeMatchReport`) desde la fuente única de verdad en dominio (`RolePermissionMatrix`), consolidando su exclusividad en el rol `Árbitro` en toda la pila: matriz RBAC y perfil de usuario (`ProfileTabView`), capa de aplicación (`ManageDigitalMatchReportUseCase`), interfaz de acta digital en modo solo lectura (`DigitalMatchReportScreen`) y políticas RLS de PostgreSQL en el esquema `vifutboldev` (`digital_match_reports` y `match_events`), preservando sin regresiones las 7 capacidades administrativas del Organizador y las notificaciones de asignación arbitral (`match_live_alerts`).

## Technical Context

**Language/Version**: Dart >=3.11.0 / Flutter (SDK 3.x), PostgreSQL SQL (Supabase `vifutboldev`)  
**Primary Dependencies**: `flutter_riverpod`, `material_ui` (sistema de diseño KickPulse), `flutter_localizations` (`app_es.arb`), `supabase_flutter` / PostgREST  
**Storage**: Almacenamiento remoto PostgreSQL/Supabase (esquema `vifutboldev` con RLS) + repositorios locales offline-first (`HybridMatchReportsRepository` / `LocalMatchReportsRepository`)  
**Testing**: `flutter_test`, `mocktail`, verificación SQL `pg_policies` / `pg_proc` sobre contenedor DEV `supabase-db`  
**Target Platform**: iOS y Android (dispositivos móviles desde `320×640` hasta `1.3x` escala tipográfica)  
**Project Type**: Aplicación móvil Clean Architecture (Domain / Application / Presentation / Infrastructure + Supabase migrations)  
**Performance Goals**: Evaluación RBAC determinista en memoria (<1 ms), cero bloqueos de UI durante inspección en solo lectura, predicados RLS `STABLE` con `SECURITY DEFINER` y caché por consulta `(SELECT ...)`  
**Constraints**: Cero regresiones sobre flujos administrativos del Organizador (torneos, sedes, inscripciones, asignación de árbitros, `matches` y `match_live_alerts`), soporte offline-first en acta arbitral asignada, textos visibles exclusivamente en español vía `l10n`  
**Scale/Scope**: 5 roles del sistema (`UserRole`), 11 capacidades (`RoleCapability`), 2 tablas RLS endurecidas (`digital_match_reports`, `match_events`), 1 función SQL auxiliar (`is_assigned_referee_for_match`), 4–5 archivos de pruebas automatizadas

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principio | Pre-Phase 0 | Post-Phase 1 | Justificación / Evidencia |
| --- | :---: | :---: | --- |
| **I. La Spec Manda** | PASS | PASS | Todo cambio responde estrictamente a `FR-001`–`FR-008` y `SC-001`–`SC-004` de [`spec.md`](spec.md). |
| **II. Integridad de Datos y Fuente de Verdad** | PASS | PASS | `RolePermissionMatrix` actúa como fuente única RBAC en dominio; PostgreSQL RLS replica la misma regla de árbitro asignado sin alterar tablas ni perder datos offline/remotos. |
| **III. Pruebas Automatizadas como Puerta de Calidad** | PASS | PASS | Se actualizan pruebas unitarias de matriz, aplicación y widgets (`ProfileTabView`, `DigitalMatchReportScreen`) incluyendo matriz de exclusividad y `320×640` @ `1.3x`. |
| **IV. Arquitectura Limpia y Separación de Responsabilidades** | PASS | PASS | Cambios delimitados por capa: `domain` (`RolePermissionMatrix`), `application` (`ManageDigitalMatchReportUseCase`), `presentation` (`DigitalMatchReportScreen`), `supabase/migrations` (RLS). |
| **V. Segregación de Roles y Fidelidad al Sistema de Diseño** | PASS | PASS | Segregación estricta Organizador vs. Árbitro manteniendo tokens KickPulse (`KickPulseColors`, `KickPulseBadge`, `DESIGN.md`). |
| **VI. Convenciones de Idioma y Nomenclatura** | PASS | PASS | Código, migración y pruebas en inglés (incluyendo renombrado `isAssignedOrOrganizer` -> `isAssignedReferee`); textos de usuario en español centralizados en `lib/l10n/app_es.arb`. |
| **VII. Resiliencia y Experiencia Móvil (`docs/MOBILE_GUIDELINES.md`)** | PASS | PASS | Se valida modo solo lectura sin intentos de escritura remota, estado offline reservado al Árbitro editable, mensajes claros en español y renderizado sin desbordamientos en `320×640` a `130%`. |

## Project Structure

### Documentation (this feature)

```text
specs/073-organizer-rbac-referee-exclusivity/
├── plan.md                                              # Este archivo (/speckit-plan)
├── research.md                                          # Phase 0: decisiones técnicas y alternativas
├── data-model.md                                        # Phase 1: matriz RBAC y políticas RLS before/after
├── quickstart.md                                        # Phase 1: guía de validación automatizada, SQL y E2E
├── contracts/
│   └── organizer-rbac-referee-exclusivity-contract.md   # Phase 1: contratos dominio, aplicación, UI y RLS
└── checklists/
    └── requirements.md                                  # Checklist de calidad de especificación
```

### Source Code (repository root)

```text
lib/
├── domain/
│   └── entities/
│       └── role_permission_matrix.dart                          # Revocar recordMatchEvents y closeMatchReport de organizer
├── application/
│   └── use_cases/
│       └── manage_digital_match_report_use_case.dart            # Auditar y preservar exclusividad de referee en mutaciones
└── presentation/
    ├── matches/
    │   └── digital_match_report_screen.dart                     # Renombrar isAssignedReferee y ocultar offline toggle si !canEdit
    └── shell/
        └── tabs/
            └── profile_tab_view.dart                            # Verificar render dinámico Permitido/Denegado (sin cambios esperados)

supabase/
└── migrations/
    └── 202612010001_restrict_match_reports_and_events_rls_to_referee.sql  # Helper + políticas *_referee_only en vifutboldev

test/
├── domain/
│   └── role_permission_matrix_test.dart                         # Actualizar test de organizer + invariante de exclusividad referee
├── application/
│   └── use_cases/
│       └── manage_digital_match_report_use_case_test.dart       # Ampliar cobertura de rechazo para organizer en todas las mutaciones
├── presentation/
│   ├── matches/
│   │   └── digital_match_report_screen_test.dart                # Validar modo solo lectura organizer (abierto/cerrado) y 320x640 @ 1.3x
│   └── shell/
│       └── profile_tab_view_test.dart                           # Validar Denegado/Permitido organizer vs referee y 320x640 @ 1.3x
└── widget/
    └── digital_match_report_widget_test.dart                    # Validar coherencia de controles solo cuando canEdit es true
```

**Structure Decision**: Se mantiene la arquitectura limpia existente por capas (`domain`, `application`, `presentation`, `supabase/migrations`, `test/`) sin introducir nuevos paquetes, tablas ni claves duplicadas de localización (`lib/l10n/app_es.arb` ya contiene las etiquetas requeridas).

## Complexity Tracking

> Sin violaciones constitucionales ni excepciones arquitectónicas requeridas.
