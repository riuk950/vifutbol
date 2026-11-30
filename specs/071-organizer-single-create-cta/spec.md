# Feature Specification: Unificar Botón de Crear Competencia en el Panel de Organización

**Feature Branch**: `071-organizer-single-create-cta`  
**Created**: 2026-11-30  
**Status**: Draft  
**Input**: User description: "/speckit-specify de Notion HU 29.3 en curso — [Épica 29] HU 29.3: Unificar Botón de Crear Competencia en el Panel de Organización (Dejar Solo Uno) (Notion: 4288442e-3f49-8171-af90-d331eb518876)"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Botón único de crear competencia en estado vacío del Panel de Organización (Priority: P1)

Como usuario autenticado con rol Organizador en ViFutbol, quiero que cuando mi Panel de Organización no tenga competencias creadas se muestre exactamente un único botón para crear competencia, sin botones repetidos en el encabezado, la tarjeta de estado vacío o el menú contextual.

**Why this priority**: Elimina la redundancia visual que confunde al organizador cuando ingresa por primera vez al Panel de Organización con cero campeonatos registrados.

**Independent Test**: Abrir el Panel de Organización autenticado como Organizador con `0` competencias creadas y verificar que existe una única acción visible para crear competencia, junto con el mensaje informativo del estado vacío y sin acciones duplicadas en encabezado, cuerpo ni menú.

**Acceptance Scenarios**:

1. **Given** un organizador autenticado con `0` competencias creadas, **When** abre el Panel de Organización, **Then** visualiza exactamente un (1) botón principal para crear competencia y el mensaje informativo de estado vacío sin otro botón adicional de creación en la tarjeta vacía ni en el encabezado o menú.

---

### User Story 2 - Botón único de crear competencia con competencias existentes (Priority: P1)

Como usuario autenticado con rol Organizador que ya gestiona campeonatos, quiero que el Panel de Organización muestre mi lista de competencias junto a exactamente un único botón para crear una nueva competencia, manteniendo coherencia visual respecto al estado vacío.

**Why this priority**: Asegura un punto de entrada predecible y limpio en cualquier momento del ciclo de vida del organizador.

**Independent Test**: Abrir el Panel de Organización como Organizador con una o más competencias cargadas y verificar que se renderizan las competencias y exactamente un (1) botón para crear una nueva competencia, con estilo y ubicación consistentes.

**Acceptance Scenarios**:

1. **Given** un organizador autenticado con una o más competencias creadas, **When** abre el Panel de Organización, **Then** visualiza el listado de sus competencias y exactamente un (1) botón principal para crear una nueva competencia.

---

### User Story 3 - Continuidad funcional, validación de perfil completo y no regresión (Priority: P1)

Como organizador en ViFutbol, quiero que el botón único conservado mantenga su texto claro en español, protección contra pulsaciones repetidas y la verificación de perfil completo antes de crear una competencia, mientras todas las demás acciones administrativas del Panel de Organización siguen operando con normalidad.

**Why this priority**: Unificar la interfaz no debe romper la compuerta de identidad ni las operaciones cotidianas de edición, cambio de estado, eliminación, noticias y copias de respaldo.

**Independent Test**: Pulsar el botón único tanto con perfil de organizador incompleto (verificando bloqueo con aviso en español y botón "Completar perfil") como con perfil completo (verificando apertura del flujo de creación sin duplicar pantallas), y verificar que editar, cambiar estado, eliminar, publicar noticia y crear respaldo continúan funcionando sin regresiones.

**Acceptance Scenarios**:

1. **Given** el botón único de crear competencia en el Panel de Organización, **When** el organizador lo pulsa con perfil incompleto, **Then** el sistema bloquea la apertura del formulario y muestra el aviso guiado con "Completar perfil".
2. **Given** el botón único de crear competencia con un organizador de perfil completo, **When** el organizador lo pulsa (incluso con toques rápidos consecutivos), **Then** inicia una sola vez el flujo de creación de competencia sin abrir pantallas duplicadas.
3. **Given** el Panel de Organización con competencias registradas, **When** el organizador usa acciones de editar, cambiar estado, eliminar, publicar noticia o respaldo, **Then** todas operan exactamente igual sin regresiones.

---

### Edge Cases

- ¿Qué ocurre al pasar de `0` competencias a `1` competencia creada, o al eliminar la última competencia pasando de `1` a `0`? La sección mantiene exactamente `1` único botón de creación visible sin saltos ni aparición temporal de un segundo botón.
- ¿Qué ocurre si el organizador realiza múltiples toques seguidos sobre el botón único? La protección contra doble tap evita abrir múltiples instancias simultáneas del formulario de creación o diálogos duplicados.
- ¿Qué ocurre en pantallas móviles compactas (`320×640`) o con escala de texto al `130%`? El botón único, el estado vacío y las tarjetas de competencias se renderizan sin desbordamientos ni etiquetas cortadas.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El Panel de Organización MUST renderizar exactamente un (1) único botón para crear competencia cuando el organizador tiene `0` competencias creadas.
- **FR-002**: El Panel de Organización MUST renderizar exactamente un (1) único botón para crear competencia cuando el organizador tiene `1` o más competencias creadas.
- **FR-003**: El Panel de Organización MUST NOT mostrar acciones o botones duplicados de creación de competencia en su encabezado, tarjeta de estado vacío, cuerpo o menú contextual.
- **FR-004**: El botón único conservado MUST mostrar texto localizado en español, respetar el sistema de diseño visual del proyecto, prevenir doble tap accidental y ejecutar la validación de perfil completo del organizador antes de iniciar la creación de competencia.
- **FR-005**: Las demás acciones administrativas del Panel de Organización (visualización de métricas, editar, cambiar estado, eliminar competencias, publicar noticias y respaldos) MUST continuar funcionando sin regresiones.
- **FR-006**: La sección de competencias del Panel de Organización con su botón único MUST renderizarse sin desbordamientos visuales en pantallas compactas (`320×640`) hasta `130%` de escala de fuente.

### Key Entities

- **Acción Única de Creación de Competencia**: Punto de entrada único dentro del Panel de Organización encargado de iniciar la creación de una nueva competencia tanto en estado vacío como con competencias activas.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: En el 100% de los estados del Panel de Organización (`0` competencias y `>= 1` competencias), existe exactamente `1` botón de crear competencia renderizado.
- **SC-002**: El 100% de las pulsaciones sobre el botón único respetan la compuerta de perfil completo del organizador (bloqueando con guía en español si está incompleto y habilitando la creación si está completo).
- **SC-003**: El 100% de las acciones administrativas restantes del Panel de Organización conservan su comportamiento esperado sin regresiones (`0` fallos).
- **SC-004**: El Panel de Organización con su botón único se renderiza sin desbordamientos visuales en resoluciones desde `320×640` a `130%` de escala tipográfica tanto en estado vacío como poblado.

## Assumptions

- Los puntos de entrada para crear competencias ubicados fuera del Panel de Organización (como el directorio general de competencias o la vista de posiciones) permanecen fuera del alcance de esta unificación y conservan su compuerta de perfil completo de HU 29.2.
