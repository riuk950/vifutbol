# Feature Specification: Actualización de Permisos del Rol Organizador (Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta)

**Feature Branch**: `073-organizer-rbac-referee-exclusivity`  
**Created**: 2026-12-01  
**Status**: Draft  
**Input**: User description: "/speckit-specify de Notion HU 29.5 en curso — [Épica 29] HU 29.5: Actualización de Permisos del Rol Organizador (Exclusividad del Árbitro para Eventos en Vivo y Cierre de Acta) (Notion: 4298442e-3f49-8118-8010-d3b55407f23c)"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Matriz de permisos actualizada en el Perfil del Organizador (Priority: P1)

Como plataforma ViFutbol y usuario autenticado con rol Organizador, quiero que la matriz de permisos refleje que ya no poseo capacidades para registrar goles y tarjetas en vivo ni firmar/cerrar actas oficiales de partido, mostrándolas claramente como "Denegado" en mi Perfil mientras mis permisos administrativos permanecen "Permitido".

**Why this priority**: Establece la regla de gobernanza RBAC desde la fuente única de verdad y garantiza transparencia inmediata para el usuario en su Perfil.

**Independent Test**: Iniciar sesión con rol Organizador, abrir la pestaña Perfil y revisar "Permisos y capacidades del rol": verificar que "Registrar goles y tarjetas en vivo" y "Firmar y cerrar el acta oficial del partido" aparecen como "Denegado", mientras gestionar torneos, gestionar sedes, aprobar inscripciones, asignar árbitros, consultar estadísticas personales, ver contenido público y ver estado de sincronización siguen como "Permitido".

**Acceptance Scenarios**:

1. **Given** un usuario autenticado con rol activo Organizador, **When** consulta la sección "Permisos y capacidades del rol" en su pestaña Perfil, **Then** las capacidades "Registrar goles y tarjetas en vivo" y "Firmar y cerrar el acta oficial del partido" se muestran como "Denegado".
2. **Given** el mismo usuario con rol Organizador, **When** revisa sus capacidades administrativas en la matriz y en su Perfil, **Then** gestionar competiciones, gestionar sedes, aprobar inscripciones, asignar árbitros, ver estadísticas personales, ver contenido público y ver sincronización en la nube continúan mostradas como "Permitido".

---

### User Story 2 - Bloqueo de registro en vivo y cierre de acta para Organizador en interfaz, aplicación y respaldo (Priority: P1)

Como plataforma ViFutbol, quiero impedir que el Organizador inicie o transicione periodos, registre eventos en vivo (goles, asistencias, tarjetas, sustituciones) o firme y cierre el acta oficial tanto en la interfaz de partidos/actas como en las reglas de aplicación y políticas de acceso del servidor, manteniendo el acta en modo de solo lectura cuando la consulte.

**Why this priority**: Previene manipulaciones administrativas sobre resultados en vivo o actas oficiales, asegurando imparcialidad arbitral de extremo a extremo.

**Independent Test**: Con rol Organizador abrir un partido y su acta digital verificando ausencia total de botones de inicio/transición de periodos, registro de goles/asistencias/tarjetas/sustituciones y firma/cierre de acta (solo lectura); invocar directamente las operaciones de registro de eventos o cierre de acta como Organizador verificando rechazo en español sin persistir cambios; y validar que las políticas del backend rechacen escrituras de Organizador.

**Acceptance Scenarios**:

1. **Given** un Organizador consultando el detalle de un partido o su acta digital, **When** se renderiza la pantalla, **Then** solo tiene acceso de solo lectura (marcador, cronología de eventos, alineaciones y resumen de acta) y no se muestra ningún control para registrar eventos en vivo ni firmar o cerrar el acta.
2. **Given** un intento directo de un usuario con rol Organizador de iniciar un partido, cambiar de tiempo/periodo, registrar un gol/asistencia/tarjeta/sustitución o firmar/cerrar un acta oficial, **When** se validan los permisos en la capa de aplicación o en las políticas de servidor, **Then** la operación es rechazada con un error claro en español de permiso denegado y `0` cambios se persisten en el acta o marcador.

---

### User Story 3 - Exclusividad preservada para el rol Árbitro (Priority: P1)

Como Árbitro autenticado en ViFutbol, quiero conservar de forma exclusiva las capacidades de registrar goles, asistencias, tarjetas y sustituciones en vivo, controlar los periodos del partido y firmar/cerrar oficialmente el acta del partido asignado, sin verme afectado por la revocación aplicada al Organizador.

**Why this priority**: Garantiza la continuidad operativa del arbitraje oficial en campo mientras se restringe el alcance del Organizador.

**Independent Test**: Iniciar sesión con rol Árbitro, verificar en Perfil que ambas capacidades ("Registrar goles y tarjetas en vivo" y "Firmar y cerrar el acta oficial del partido") aparecen como "Permitido", iniciar un partido asignado, registrar eventos en vivo y firmar/cerrar oficialmente el acta comprobando persistencia completa.

**Acceptance Scenarios**:

1. **Given** un usuario autenticado con rol activo Árbitro, **When** consulta la sección "Permisos y capacidades del rol" en Perfil, **Then** "Registrar goles y tarjetas en vivo" y "Firmar y cerrar el acta oficial del partido" aparecen como "Permitido".
2. **Given** un Árbitro gestionando un partido asignado en el acta digital, **When** inicia el partido, registra goles, tarjetas o sustituciones y firma/cierra el acta oficial, **Then** todas las operaciones se ejecutan y persisten sin restricciones.

---

### Edge Cases

- ¿Qué ocurre si el Organizador realiza tareas administrativas previas al partido (crear/programar encuentros, generar calendario, asignar árbitros, aprobar equipos o jugadores)? Todas esas acciones administrativas siguen plenamente habilitadas sin regresión.
- ¿Qué ocurre cuando un Organizador abre un acta ya cerrada o en curso para auditoría? Puede consultar en modo solo lectura toda la información del acta (marcador, eventos, sanciones y firma arbitral), sin controles de modificación.
- ¿Qué ocurre con los demás roles no arbitrales (Entrenador, Jugador, Aficionado)? Mantienen ambas capacidades arbitrales denegadas en matriz, aplicación, interfaz y servidor.
- ¿Qué ocurre en pantallas móviles compactas (`320×640`) o con escala tipográfica al `130%`? La lista de permisos en Perfil y la vista de solo lectura del acta digital se renderizan sin desbordamientos ni etiquetas recortadas.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: La matriz de permisos por rol MUST revocar al rol Organizador las capacidades de registrar eventos en vivo de partido y firmar/cerrar el acta oficial del partido.
- **FR-002**: Las capacidades de registrar eventos en vivo y firmar/cerrar el acta oficial del partido MUST ser exclusivas del rol Árbitro entre los cinco roles del sistema.
- **FR-003**: El rol Organizador MUST conservar intactas todas sus capacidades administrativas (gestionar competiciones, gestionar sedes, aprobar inscripciones, asignar árbitros, consultar estadísticas personales, consultar contenido público y visualizar estado de sincronización).
- **FR-004**: La sección de permisos del Perfil MUST mostrar al Organizador "Registrar goles y tarjetas en vivo" y "Firmar y cerrar el acta oficial del partido" como **Denegado**, y mostrarlas al Árbitro como **Permitido**.
- **FR-005**: Las vistas de detalle de partido y acta digital MUST ocultar todos los controles de inicio/transición de periodos, registro de eventos en vivo (goles, asistencias, tarjetas, sustituciones) y firma/cierre del acta para el rol Organizador, ofreciendo únicamente visualización de solo lectura.
- **FR-006**: Las reglas de negocio en la capa de aplicación MUST rechazar cualquier solicitud de un Organizador para iniciar o transicionar periodos, registrar eventos en vivo o firmar/cerrar el acta oficial, devolviendo un mensaje claro en español de autorización denegada sin persistir cambios.
- **FR-007**: Las políticas de acceso en el servidor de datos para actas oficiales y eventos en vivo MUST restringir la escritura y cierre exclusivamente al rol Árbitro (árbitro asignado al encuentro) e impedir escrituras del rol Organizador, preservando el acceso de lectura autorizado.
- **FR-008**: Todos los mensajes de permiso denegado, avisos de solo lectura y etiquetas de capacidades MUST presentarse en español y renderizarse sin desbordamientos en pantallas compactas (`320×640`) hasta `130%` de escala de fuente.

### Key Entities

- **Matriz de Permisos por Rol**: Definición centralizada de las capacidades administrativas y arbitrales asignadas a cada uno de los cinco roles de la plataforma.
- **Exclusividad Arbitral de Acta y Eventos en Vivo**: Regla transversal (interfaz, aplicación y servidor) que restringe la modificación de eventos en vivo y el cierre oficial del acta únicamente al Árbitro.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de las validaciones de permiso sobre registro de eventos en vivo y cierre de acta oficial para el rol Organizador retornan denegado en la matriz de permisos, el Perfil, la lógica de aplicación y las políticas de servidor, con `0` escrituras no autorizadas persistidas.
- **SC-002**: El 100% de las capacidades administrativas del Organizador continúan operando sin regresiones (`0` permisos administrativos afectados).
- **SC-003**: El 100% de los flujos arbitrales de un Árbitro asignado (transiciones de periodo, registro de eventos en vivo y firma/cierre del acta) continúan operando con éxito.
- **SC-004**: La vista de permisos en Perfil y la vista de solo lectura del acta se renderizan con `0` desbordamientos visuales en resoluciones desde `320×640` a `130%` de escala de fuente.

## Assumptions

- La programación de calendario, creación/reprogramación de encuentros pre-partido, asignación de árbitros y cierre administrativo de temporada son responsabilidades administrativas del Organizador y permanecen habilitadas.
