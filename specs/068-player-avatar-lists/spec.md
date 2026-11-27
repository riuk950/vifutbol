# Feature Specification: Reemplazo de Número por Avatar del Jugador en Lista de Jugadores y Plantilla del Equipo

**Feature Branch**: `068-player-avatar-lists`  
**Created**: 2026-11-27  
**Status**: Draft  
**Input**: User description: "/speckit-specify de Notion HU 28.3 en curso — [Épica 28] HU 28.3: Reemplazo de Número por Avatar del Jugador en Lista de Jugadores y Plantilla del Equipo (Notion: 4258442e-3f49-81c7-bce6-c92aa2ecda5e)"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Avatar circular en el Directorio de Jugadores (Priority: P1)

Como usuario de ViFutbol (en cualquier rol o modo visitante), quiero que cada elemento del Directorio de Jugadores muestre en su espacio visual principal izquierdo el avatar circular del jugador en lugar del círculo con el número de camiseta, para identificar visualmente a cada deportista con rapidez y coherencia respecto a su perfil.

**Why this priority**: El Directorio de Jugadores es el principal listado de consulta transversal entre campeonatos y equipos; reemplazar la insignia numérica por el rostro del jugador aporta valor visual inmediato a todos los usuarios.

**Independent Test**: Abrir el Directorio de Jugadores con deportistas que tienen foto de perfil y otros sin foto; verificar que todas las filas muestran un avatar circular a la izquierda, que ninguna muestra el círculo numérico `#N`, y que quienes no tienen foto exhiben un avatar circular de respaldo limpio.

**Acceptance Scenarios**:

1. **Given** jugadores registrados en el directorio donde al menos uno cuenta con foto de perfil y otro no tiene foto, **When** el usuario consulta el Directorio de Jugadores, **Then** cada tarjeta muestra un avatar circular en el espacio principal izquierdo (foto del jugador si existe, o respaldo circular con iniciales o ícono de persona si falta) y no se renderiza el círculo numérico `#N`.

---

### User Story 2 - Avatar circular en Plantilla del Equipo, Detalle de Nómina y Panel Técnico (Priority: P1)

Como usuario (aficionado, entrenador, organizador, jugador o árbitro), quiero ver el avatar circular del jugador en lugar del círculo con el número de camiseta dentro de la Plantilla del Equipo, el Detalle de Nómina del Equipo y la Nómina Posicional del Panel Técnico, agrupados por sus bloques tácticos.

**Why this priority**: Unifica la identidad visual del jugador en todas las vistas de equipo y gestión técnica sin mantener listados inconsistentes que aún dependan del dorsal circular.

**Independent Test**: Abrir la pestaña Plantilla del Equipo, la pantalla de Detalle de Nómina del Equipo y la Nómina Posicional del Panel Técnico con jugadores asignados por posición; verificar que cada fila en Porteros, Defensas, Mediocampistas y Delanteros presenta su avatar circular y omite el círculo numérico `#N`, manteniendo el ordenamiento ascendente por dorsal.

**Acceptance Scenarios**:

1. **Given** un equipo con jugadores inscritos en sus diferentes líneas tácticas, **When** el usuario abre la Plantilla del Equipo o el Detalle de Nómina del Equipo, **Then** cada fila muestra el avatar circular del jugador en la posición principal izquierda y omite el círculo numérico `#N`.
2. **Given** un entrenador consultando la Nómina Posicional en su Panel Técnico, **When** revisa los bloques de Porteros, Defensas, Mediocampistas y Delanteros, **Then** cada jugador aparece con su avatar circular conservando el orden táctico por dorsal.

---

### User Story 3 - Resiliencia offline, fallos de carga y propagación consistente de foto (Priority: P2)

Como usuario consultando listados en canchas con conectividad intermitente o sin conexión, quiero que las fotos de perfil de los jugadores se propaguen desde el registro remoto y la caché local offline hacia todos los listados, y que ante cualquier fallo de red o archivo faltante el avatar muestre automáticamente su respaldo circular sin errores visuales ni saltos al desplazarse.

**Why this priority**: En entornos deportivos reales la red suele ser inestable; un componente de avatar único y tolerante a fallos previene imágenes rotas, excepciones y desbordamientos en listas largas.

**Independent Test**: Simular jugadores con URL remota válida, URL remota fallida o dispositivo sin conexión, y archivo local offline; confirmar que los listados cargan fluidamente, aplican recorte circular uniforme y muestran el respaldo circular sin errores ni desbordamiento en pantallas compactas (`320×640` al `130%` de escala de texto).

**Acceptance Scenarios**:

1. **Given** un jugador cuya foto de perfil acaba de actualizarse o recuperarse desde almacenamiento remoto o caché local offline, **When** se consultan el Directorio de Jugadores o las vistas de plantilla del equipo, **Then** el avatar correspondiente refleja la foto actualizada sin duplicar ni perder el dato del número de camiseta del registro.
2. **Given** que la imagen remota de un jugador falla al descargarse, el archivo local no existe o el dispositivo está sin conexión, **When** se renderiza la fila en cualquier listado o plantilla, **Then** el avatar transiciona limpiamente al estado de respaldo circular sin excepciones ni alteración de dimensiones.

---

### Edge Cases

- ¿Qué ocurre cuando un jugador no tiene fotografía registrada o tiene una cadena vacía? Se renderiza un avatar circular de respaldo limpio (iniciales del nombre o ícono por defecto de persona) con dimensiones uniformes.
- ¿Qué ocurre cuando la URL remota del avatar responde con error o falla la conectividad durante el desplazamiento? El avatar degrada silenciosamente al respaldo circular sin mostrar cuadros rotos ni lanzar excepciones en pantalla.
- ¿Qué ocurre cuando existe una ruta de archivo local offline que luego fue borrada o movida? El componente detecta que el archivo local no está disponible y muestra el avatar circular de respaldo sin fallar.
- ¿Qué ocurre con el número de camiseta del jugador tras eliminarlo del círculo principal de la fila? El número de camiseta se conserva íntegro en los datos del jugador para ordenamiento ascendente de plantilla, actas de partido e inscripciones.
- ¿Qué ocurre en listas extensas sobre pantallas compactas (`320×640`) o con accesibilidad de texto al `130%`? El tamaño fijo del avatar circular, el recorte proporcional y la alineación flexible de nombre/insignias evitan desbordamientos y mantienen desplazamiento fluido.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El sistema MUST mostrar el avatar circular del jugador en el espacio visual principal izquierdo de cada elemento del Directorio de Jugadores, eliminando el círculo con el número de camiseta (`#N`).
- **FR-002**: El sistema MUST mostrar el avatar circular del jugador en el espacio visual principal izquierdo de cada fila de jugador en la Plantilla del Equipo, el Detalle de Nómina del Equipo y la Nómina Posicional del Panel Técnico, eliminando el círculo con el número de camiseta (`#N`).
- **FR-003**: El sistema MUST unificar la presentación del avatar circular mediante un único componente reutilizable compatible con imagen remota, imagen local offline y respaldo circular limpio (iniciales o ícono por defecto).
- **FR-004**: El sistema MUST propagar la referencia de fotografía de perfil del jugador de forma consistente desde los registros remotos y la caché local offline hacia todas las proyecciones de listado y plantilla.
- **FR-005**: Ante URLs remotas inalcanzables, imágenes corruptas o rutas locales inexistentes, el avatar MUST mostrar automáticamente el estado de respaldo circular sin generar errores visibles ni bloquear el desplazamiento de la lista.
- **FR-006**: El sistema MUST conservar el atributo numérico del dorsal en el modelo de cada jugador para mantener el ordenamiento ascendente de las plantillas y las operaciones de inscripción o partido.
- **FR-007**: El avatar circular MUST mantener tamaño uniforme, recorte proporcional de cobertura completa y diseño sin desbordamientos visuales en pantallas compactas (desde `320×640`) con escalado de fuente de accesibilidad hasta `130%`.

### Key Entities

- **Elemento de Lista de Jugador**: Proyección de un jugador inscrito para directorios y plantillas que conserva nombre completo, posición táctica, elegibilidad, dorsal (para ordenamiento y gestión) y referencia opcional a fotografía de avatar.
- **Avatar Circular de Jugador**: Representación visual reutilizable de tamaño uniforme con recorte circular completo que prioriza la foto del jugador (remota o local) y ofrece un respaldo gráfico determinista cuando no está disponible.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de las filas en el Directorio de Jugadores, Plantilla del Equipo, Detalle de Nómina y Nómina Posicional del Panel Técnico muestran el avatar circular en el espacio principal izquierdo y `0` filas muestran el antiguo círculo numérico `#N`.
- **SC-002**: El 100% de los jugadores con fotografía válida muestran su avatar y el 100% de los casos sin foto o con error de carga muestran el avatar de respaldo circular con `0` excepciones de renderizado.
- **SC-003**: El 100% de las plantillas por bloque táctico conservan el ordenamiento ascendente por número de camiseta tras la sustitución visual del avatar.
- **SC-004**: Las cuatro vistas actualizadas pasan verificación automatizada y visual sin desbordamientos en resoluciones compactas desde `320×640` y escala de texto al `130%`.

## Assumptions

- El reemplazo visual del círculo `#N` por el avatar del jugador aplica específicamente a las cuatro vistas de listado y plantilla (Directorio de Jugadores, Plantilla del Equipo, Detalle de Nómina del Equipo y Nómina Posicional del Panel Técnico); las pantallas de alineación de partido y los formularios donde el entrenador digita el número de dorsal conservan la gestión numérica del dorsal.
- Como respaldo visual cuando no hay foto o falla la descarga, tanto las iniciales derivadas del nombre completo como el ícono estándar de persona dentro de un contenedor circular estilizado con la paleta oficial cumplen la experiencia esperada.
