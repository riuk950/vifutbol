# Feature Specification: Ajuste de Registro de Equipo — Sin Asignación a Competencia y Retorno Reactivo al Panel Técnico

**Feature Branch**: `065-team-registration-no-tournament`

**Created**: 2026-11-27

**Status**: Draft

**Input**: User description: "/speckit-specify de Notion HU 27.4 en curso — [Épica 27] HU 27.4: Ajuste de Registro de Equipo: Quitar Asignación a Competencia y Retorno con Actualización al Panel Técnico"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Registro de Equipo Autónomo sin Selector de Competencia (Priority: P1)

Como entrenador registrado en ViFutbol, quiero que el formulario de "Registrar equipo" no incluya ningún campo de asignación a competencias o campeonatos para crear siempre mis equipos de forma autónoma respetando la separación de permisos por rol (RBAC), donde únicamente el organizador inscribe equipos en competiciones.

**Why this priority**: Elimina de raíz la violación de control de acceso por roles (y los fallos al intentar inscribir un equipo desde el formulario de creación), asegurando que el registro de equipo se enfoque exclusivamente en la identidad institucional del club.

**Independent Test**: Se puede probar abriendo la pantalla de "Registrar equipo" como entrenador, recorriendo todo el formulario y verificando que no existe ningún selector de campeonato/competencia, y completando el registro con nombre, sigla, delegado, fecha de creación, colores distintivos y escudo circular opcional para confirmar que se guarda como equipo autónomo.

**Acceptance Scenarios**:

1. **Given** que un entrenador autenticado abre la pantalla "Registrar equipo", **When** recorre todos los campos del formulario, **Then** no visualiza ningún selector ni sección para asignar el equipo a una competencia o campeonato.
2. **Given** que el entrenador diligencia nombre, sigla, delegado, fecha de creación, colores distintivos y escudo opcional en "Registrar equipo", **When** confirma el registro, **Then** el equipo se crea como club autónomo sin inscripción a ningún campeonato, con protección contra envíos duplicados y persistencia local y remota.
3. **Given** que un entrenador intenta inscribir un equipo directamente a un campeonato mediante el flujo de creación de equipos, **When** se validan las reglas de negocio por rol, **Then** el sistema rechaza la inscripción directa de equipos a campeonatos por parte del entrenador.

---

### User Story 2 - Retorno Automático y Actualización Inmediata del Panel Técnico (Priority: P1)

Como entrenador autenticado, quiero que al finalizar exitosamente el registro de un equipo la aplicación regrese automáticamente al Panel Técnico mostrando de inmediato mi nuevo equipo y sus métricas actualizadas sin tener que recargar manualmente ni reiniciar la aplicación.

**Why this priority**: Garantiza retroalimentación inmediata y continuidad fluida en el flujo principal del entrenador, evitando que el usuario vea el estado vacío o datos desactualizados tras crear su club.

**Independent Test**: Se puede probar ingresando al Panel Técnico (con 0 o más equipos previos), abriendo "Registrar equipo", completando el formulario y guardando; al finalizar, verificar que se muestra el mensaje de confirmación en español, se regresa automáticamente al Panel Técnico y el nuevo equipo aparece seleccionado con su escudo circular, colores, delegado y contadores actualizados al instante.

**Acceptance Scenarios**:

1. **Given** que un entrenador accede a "Registrar equipo" desde el Panel Técnico (en estado vacío o con equipos previos), **When** guarda exitosamente un nuevo equipo, **Then** la pantalla de registro se cierra regresando automáticamente al Panel Técnico, se muestra un mensaje de confirmación en español y el Panel Técnico refleja de inmediato el equipo recién creado (nombre, escudo circular, colores distintivos, delegado y métricas de plantilla) sin recarga manual.
2. **Given** que un entrenador registra un equipo abriendo "Registrar equipo" desde otra sección (como el Directorio de Equipos), **When** el guardado finaliza exitosamente, **Then** los datos de equipos y del directorio se actualizan inmediatamente y el entrenador es dirigido/devuelto al Panel Técnico con el equipo recién creado visible y activo.
3. **Given** que el entrenador guarda un equipo sin conexión a internet, **When** regresa al Panel Técnico, **Then** el nuevo equipo aparece de inmediato en el Panel Técnico desde el almacenamiento local y queda encolado para sincronización automática al recuperar conectividad.

---

### User Story 3 - Exclusividad del Organizador para Inscribir Equipos en Competiciones (Priority: P2)

Como organizador de campeonatos, quiero seguir contando con la capacidad exclusiva de buscar e inscribir equipos autónomos en mis competiciones desde la gestión de campeonatos para controlar oficialmente qué clubes participan en cada torneo.

**Why this priority**: Preserva el flujo oficial de inscripción de equipos bajo el control exclusivo del rol Organizador sin regresiones tras retirar la asignación desde el registro de equipos.

**Independent Test**: Se puede probar registrando un equipo autónomo como entrenador y luego ingresando como organizador al detalle de una competición abierta para verificar que el equipo aparece disponible para inscripción y se inscribe correctamente.

**Acceptance Scenarios**:

1. **Given** que un entrenador registró un equipo autónomo desde "Registrar equipo", **When** un organizador accede a la gestión de equipos de una competición editable, **Then** el organizador puede encontrar e inscribir dicho equipo al campeonato sin impedimentos.

---

### Edge Cases

- ¿Qué ocurre cuando un entrenador abre el formulario en modo edición para un equipo que ya fue inscrito previamente por un organizador en un campeonato? El formulario no muestra selector de asignación a competencia y al guardar actualiza únicamente los datos institucionales del equipo (nombre, sigla, delegado, fecha de creación, colores y escudo) preservando intacta su inscripción existente.
- ¿Qué ocurre si el entrenador pulsa varias veces el botón "Registrar equipo" mientras se está guardando? El botón entra en estado de carga y bloquea envíos duplicados hasta concluir la operación.
- ¿Qué ocurre si el entrenador modifica campos en "Registrar equipo" y presiona volver sin guardar? El sistema solicita confirmación antes de descartar los cambios no guardados y regresa sin alterar el Panel Técnico.
- ¿Qué ocurre si falla el guardado por validación (por ejemplo, nombre duplicado o colores idénticos) o por error de red no recuperable? El usuario permanece en el formulario con sus datos intactos y recibe un mensaje claro en español para corregir o reintentar.
- ¿Qué ocurre si un organizador crea un equipo desde el formulario de registro general? El formulario tampoco incluye asignación a torneo; el club se crea autónomo y luego se inscribe desde el flujo de gestión de competiciones.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: La pantalla "Registrar equipo" (y cualquier diálogo o flujo residual de creación de equipo) MUST eliminar por completo el campo y la sección de selección/asignación a campeonato o competencia.
- **FR-002**: Todo equipo creado desde el flujo de "Registrar equipo" MUST registrarse como equipo autónomo (sin asociación a ningún campeonato).
- **FR-003**: Las reglas de negocio de creación de equipos MUST impedir que un entrenador inscriba directamente un equipo en un campeonato durante la creación; únicamente el rol Organizador MUST poder inscribir equipos a campeonatos desde la gestión de competiciones.
- **FR-004**: Al abrir "Registrar equipo" no MUST ejecutarse ninguna consulta innecesaria del catálogo de campeonatos ni mantenerse estado residual de campeonato seleccionado.
- **FR-005**: Al guardar exitosamente un equipo como entrenador, el sistema MUST mostrar el mensaje de confirmación en español, regresar automáticamente al Panel Técnico y actualizar de inmediato el estado del Panel Técnico y del directorio de equipos para mostrar el equipo recién creado (nombre, escudo circular, colores distintivos, delegado, fecha de creación y métricas de plantilla) sin recarga manual.
- **FR-006**: Al editar un equipo existente desde el Panel Técnico, el formulario MUST omitir el selector de competencia y conservar intacta cualquier inscripción a campeonato que el equipo ya tuviera registrada previamente.
- **FR-007**: El flujo de registro MUST mantener el bloqueo contra envíos duplicados (`single-flight`), la confirmación al salir con cambios sin guardar, la resiliencia offline-first y todos los mensajes visibles en español centralizados mediante localización.

### Key Entities *(include if feature involves data)*

- **Equipo Autónomo**: Club registrado con identificador único, propietario entrenador, nombre, nombre normalizado, sigla, delegado, fecha de creación, colores primario y secundario, y escudo circular opcional, sin vinculación inicial a un campeonato.
- **Inscripción a Competición**: Vinculación oficial entre un equipo y un campeonato, gestionada exclusivamente por el rol Organizador desde la administración de competiciones.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de los flujos de "Registrar equipo" presentan 0 campos de asignación a competencia y crean equipos autónomos válidos.
- **SC-002**: El 100% de los registros exitosos realizados por un entrenador regresan automáticamente al Panel Técnico y muestran el equipo recién creado con sus datos completos en menos de 1 segundo sin intervención manual.
- **SC-003**: El 0% de los intentos de creación de equipo por un entrenador generan inscripciones directas a campeonatos o envíos duplicados.
- **SC-004**: El 100% de los equipos autónomos creados por entrenadores permanecen disponibles para ser inscritos en competiciones por un Organizador.

## Assumptions

- La inscripción de equipos existentes en campeonatos por parte del Organizador ya existe en la gestión de competiciones y se conserva sin cambios funcionales.
- Los campos obligatorios y validaciones institucionales de "Registrar equipo" (nombre ≥ 3 caracteres único normalizado, sigla 2–4 caracteres, delegado, fecha de creación no futura, colores primario y secundario distintos y escudo circular opcional ≤ 5 MB) permanecen vigentes según las historias previas de la Épica 27.
- Todos los textos visibles de la interfaz permanecen en español centralizados mediante `l10n`, y el código técnico y pruebas automatizadas se mantienen en inglés conforme a la Constitución del proyecto.
