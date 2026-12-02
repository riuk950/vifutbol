# Data Model: Perfil Completo del Organizador (HU 29.1)

**Feature**: `069-organizer-full-profile-id`  
**Date**: 2026-11-30

## 1. Tabla `vifutboldev.organizer_profiles` (PostgreSQL / Supabase)

Columnas añadidas mediante `202611300001_organizer_profile_personal_data_and_documents.sql`:

| Columna | Tipo | Obligatoria (al completar) | Descripción |
| --- | --- | --- | --- |
| `user_account_id` | `uuid` (PK/FK) | Sí | Referencia a `vifutboldev.user_accounts(id)` |
| `organization_name` | `text` | Sí | Nombre de la organización o entidad organizadora |
| `base_city` | `text` | Sí | Ciudad base de operación de campeonatos |
| `phone` | `text` | Sí | Teléfono de contacto del organizador |
| `first_name` | `text` | **Sí** | **Nuevo**: Primer nombre |
| `second_name` | `text` | No | **Nuevo**: Segundo nombre (opcional) |
| `first_surname` | `text` | **Sí** | **Nuevo**: Primer apellido |
| `second_surname` | `text` | No | **Nuevo**: Segundo apellido (opcional) |
| `sex` | `text` | **Sí** | **Nuevo**: Sexo (`M` / `F` / `O` o etiqueta normalizada) |
| `birth_date` | `date` | **Sí** | **Nuevo**: Fecha de nacimiento (`edad >= 18 años`) |
| `blood_type` | `text` | **Sí** | **Nuevo**: Grupo sanguíneo y factor RH |
| `department` | `text` | **Sí** | **Nuevo**: Departamento de Colombia |
| `municipality` | `text` | **Sí** | **Nuevo**: Municipio de Colombia |
| `document_front_url` | `text` | **Sí** | **Nuevo**: Ruta privada Storage de cara frontal de cédula |
| `document_back_url` | `text` | **Sí** | **Nuevo**: Ruta privada Storage de cara posterior de cédula |
| `updated_at` | `timestamptz` | Sí | Marca temporal UTC de última actualización |

## 2. Entidad de Dominio `RoleProfileData` y `UserAccount`

- `RoleProfileData` (`lib/domain/entities/role_profile_data.dart`) **ya contiene** `firstName`, `secondName`, `firstSurname`, `secondSurname`, `sex`, `birthDate`, `bloodType`, `department`, `municipality`, `documentFrontUrl`, `documentBackUrl`, `organizationName` y `baseCity`. No requiere nuevos campos en el DTO.
- `UserAccount.isProfileCompleteForActiveRole` (`lib/domain/entities/user_account.dart`) para `case UserRole.organizer:`:
  - `hasPhone` (`phone` no vacío)
  - `hasDoc` (`documentId` no vacío)
  - `firstName` no vacío
  - `firstSurname` no vacío
  - `sex` no vacío
  - `birthDate != null && PlayerPersonalDataUtils.calculateAge(birthDate) >= 18`
  - `bloodType` no vacío
  - `department` no vacío
  - `municipality` no vacío
  - `organizationName` no vacío
  - `baseCity` no vacío
  - `documentFrontUrl` no vacío
  - `documentBackUrl` no vacío
  - (`secondName` y `secondSurname` son opcionales)

## 3. Reglas de Validación en Formulario (`OrganizerPersonalDataScreen`)

- Campos obligatorios de texto no vacíos tras `trim()`.
- Fecha de nacimiento seleccionada y con edad calculada `>= 18` años (`PlayerPersonalDataUtils.calculateAge(birthDate) >= 18`).
- Departamento seleccionado perteneciente a `ColombiaLocationsCatalog` y municipio válido dentro del departamento elegido.
- Ambas imágenes de cédula (`frontPath` / `documentFrontUrl` y `backPath` / `documentBackUrl`) seleccionadas o previamente almacenadas; solo se suben las rutas locales nuevas antes de invocar `completeRoleProfile`.
