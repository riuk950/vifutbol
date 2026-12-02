# Feature Specification: Tab Favoritos para Visitantes (Incentivo al Registro) y Seguimiento de Equipos para Aficionado

**Feature Branch**: `075-guest-favorites-team-following`  
**Created**: 2026-12-01  
**Status**: Draft  
**Input**: User description: "Notion HU 30.2 en curso — [Épica 30] HU 30.2: Tab Favoritos para Visitantes (Incentivo al Registro) y Seguimiento de Equipos para Aficionado (4298442e-3f49-81d1-af30-c442f3b775c0)"

## Clarifications

### Session 2026-12-01

- Q: ¿Cómo debe gestionarse el almacenamiento de los equipos favoritos del Aficionado respecto a competencias, jugadores y los equipos seguidos previamente en el sistema de alertas por torneo? → A: Opción C — Unificar Equipos dentro del mismo sistema de Favoritos que Competencias y Jugadores (sin requerir torneo obligatorio) y migrar de forma idempotente los equipos favoritos previos de cada Aficionado para que aparezcan automáticamente en Favoritos.
- Q: ¿Qué debe ocurrir cuando un usuario visitante o sin sesión pulsa el botón de seguir sobre un equipo, competencia o jugador desde un directorio o vista de detalle? → A: Opción A — Mostrar un aviso breve en español invitando a registrarse o iniciar sesión con botón de acción directo ("Iniciar sesión") hacia la pantalla de autenticación (`0` escrituras persistidas).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Pestaña "Favoritos" visible para visitantes / sin sesión con incentivo al registro y ocultamiento para otros roles (Priority: P1)

Como usuario visitante (sin sesión iniciada o en modo visitante sin cuenta registrada) en ViFutbol, quiero ver el destino **"Favoritos"** en el menú de navegación inferior y, al seleccionarlo, encontrar un mensaje claro en español que me explique que al registrarme podré seguir mis competencias, equipos y jugadores favoritos junto con un botón directo para crear cuenta o iniciar sesión; mientras que los usuarios autenticados con roles distintos a Aficionado (`Organizador`, `Entrenador`, `Árbitro`, `Jugador`) continúan viendo únicamente sus tres pestañas operativas sin acceso a **"Favoritos"**.

**Why this priority**: Es el núcleo de conversión y visibilidad de HU 30.2 (MVP). Permite que cualquier visitante descubra el valor de la funcionalidad de Favoritos desde el primer ingreso a la aplicación sin romper la segregación estricta de roles para Organizadores, Entrenadores, Árbitros y Jugadores.

**Independent Test**: Abrir la aplicación como usuario sin sesión iniciada y como usuario en modo visitante; verificar que el menú inferior muestre las cuatro opciones en orden `Partidos · Favoritos · Noticias · Perfil`, abrir **"Favoritos"**, comprobar la vista de incentivo al registro con su llamado a la acción principal hacia el flujo de autenticación, y verificar por separado que Organizador, Entrenador, Árbitro y Jugador autenticados solo visualizan tres destinos (`Partidos · Noticias · Perfil`).

**Acceptance Scenarios**:

1. **Given** que un usuario accede a la aplicación sin sesión iniciada o en modo visitante sin cuenta registrada, **When** observa el menú de navegación inferior, **Then** visualiza exactamente cuatro pestañas en orden `Partidos · Favoritos · Noticias · Perfil`.
2. **Given** que el usuario visitante o sin sesión selecciona la pestaña **"Favoritos"**, **When** se renderiza su contenido, **Then** visualiza una pantalla clara y atractiva en español explicando que al crear una cuenta o iniciar sesión podrá seguir sus competencias, equipos y jugadores favoritos, junto con un único botón de acción principal (*"Crear cuenta o iniciar sesión"*).
3. **Given** que el usuario visitante presiona el botón de llamado a la acción en **"Favoritos"**, **When** confirma la acción (incluso ante pulsaciones repetidas rápidas), **Then** navega de forma única hacia el flujo de bienvenida e inicio de sesión sin provocar bloqueos ni aperturas duplicadas.
4. **Given** que un usuario tiene sesión iniciada con rol activo `Organizador`, `Entrenador`, `Árbitro` o `Jugador`, **When** observa o navega por el menú de navegación inferior, **Then** visualiza únicamente tres pestañas (`Partidos · Noticias · Perfil`), sin acceso a **"Favoritos"**.

---

### User Story 2 - Seguimiento y gestión de Equipos en "Favoritos", Directorio de Equipos y Detalle de Equipo para Aficionado autenticado (Priority: P1)

Como Aficionado autenticado en ViFutbol, quiero poder marcar y desmarcar **Equipos** como favoritos desde el Directorio de Equipos y desde la vista de Detalle de Equipo, y consultar todos mis equipos seguidos dentro de una categoría dedicada **"Equipos"** en la pestaña **"Favoritos"** (con su escudo circular, nombre, acceso directo al detalle y opción de dejar de seguir), para centralizar el seguimiento de clubes junto con mis competencias y jugadores preferidos.

**Why this priority**: Completa las tres entidades deportivas principales del sistema de Favoritos para el Aficionado (competencias, equipos y jugadores), asegurando continuidad visual y funcional tanto para clubes inscritos en torneos como para equipos registrados de manera autónoma.

**Independent Test**: Iniciar sesión como Aficionado autenticado, seguir un equipo desde el Directorio de Equipos o desde el Detalle de Equipo, abrir la pestaña **"Favoritos"**, confirmar que aparece en la sección **"Equipos"** con su escudo circular y nombre, navegar con un toque al detalle del equipo y usar **"Dejar de seguir"** para eliminarlo en local y en la nube.

**Acceptance Scenarios**:

1. **Given** que un Aficionado autenticado visualiza el Directorio de Equipos o la pantalla de Detalle de Equipo, **When** presiona el control de favorito junto a un equipo (esté o no inscrito en un torneo), **Then** el equipo cambia de inmediato al estado seguido, muestra una confirmación breve en español y se persiste sin duplicados en local y en la nube.
2. **Given** que un Aficionado autenticado sigue al menos un equipo, **When** abre la pestaña **"Favoritos"**, **Then** visualiza una sección **"Equipos"** (junto con **"Competencias"** y **"Jugadores"** cuando existan) donde cada equipo seguido muestra su escudo circular (con emblema visual alternativo si no tiene imagen o no hay red), su nombre e información contextual corta.
3. **Given** que el Aficionado autenticado visualiza un equipo dentro de **"Favoritos"**, **When** toca la tarjeta del equipo, **Then** navega directamente a la vista de detalle de ese equipo.
4. **Given** que el Aficionado autenticado presiona la acción **"Dejar de seguir"** en un equipo desde **"Favoritos"**, el Directorio de Equipos o el Detalle de Equipo, **When** se completa la operación, **Then** el equipo desaparece del listado de **"Favoritos"**, el botón vuelve a estado no seguido en toda la aplicación y el cambio queda sincronizado.
5. **Given** que un Aficionado autenticado aún no sigue competencias, equipos ni jugadores, **When** abre la pestaña **"Favoritos"**, **Then** visualiza el estado vacío en español con accesos directos para explorar **Competencias**, **Equipos** y **Jugadores**.

---

### User Story 3 - Sugerencias de Equipos al completar el perfil del Aficionado e invitación sin persistencia para visitantes (Priority: P1)

Como Aficionado autenticado que completa o actualiza su perfil, quiero ver una lista opcional de **Equipos** sugeridos (además de competencias y jugadores) para empezar a seguirlos al instante tras guardar mi perfil; y como usuario visitante que navega por directorios o vistas de detalle, quiero recibir una invitación clara para registrarme si intento seguir un equipo, competencia o jugador sin generar errores ni registros locales inválidos.

**Why this priority**: Conecta el onboarding del Aficionado con el descubrimiento inmediato de equipos reales y protege la integridad de los datos ante interacciones de usuarios no autenticados.

**Independent Test**: Abrir el formulario de perfil de Aficionado con equipos disponibles en el catálogo, seleccionar uno o varios equipos sugeridos junto con el avatar obligatorio y guardar verificando que aparecen de inmediato en **"Favoritos"**; por otro lado, iniciar en modo visitante e intentar seguir un equipo verificando la invitación en español y cero escrituras persistidas.

**Acceptance Scenarios**:

1. **Given** que un Aficionado autenticado abre el flujo de completar o editar su perfil, **When** existen equipos registrados en la plataforma, **Then** visualiza una sección opcional de **Equipos** sugeridos (con los equipos ya seguidos preseleccionados) junto con competencias y jugadores sugeridos.
2. **Given** que el Aficionado autenticado selecciona su foto de avatar obligatoria y marca uno o más equipos sugeridos antes de presionar **"Guardar perfil"**, **When** la operación finaliza con éxito, **Then** su perfil queda completo y todos los equipos marcados aparecen inmediatamente en la sección **"Equipos"** de **"Favoritos"** (manteniendo la validez de guardar únicamente con el avatar si no existen sugerencias o no marca ninguna).
3. **Given** que un usuario está en modo visitante o sin sesión iniciada y presiona el control de seguir en un equipo, competencia o jugador desde los directorios o vistas de detalle, **When** ejecuta la acción, **Then** el sistema muestra un aviso breve en español invitándolo a iniciar sesión o crear una cuenta con una acción directa (*"Iniciar sesión"*) hacia el flujo de autenticación, sin modificar la lista local ni enviar escrituras a la nube.
4. **Given** que un usuario tiene rol activo `Organizador`, `Entrenador`, `Árbitro` o `Jugador`, **When** navega por el Directorio de Equipos o el Detalle de Equipo, **Then** los controles para marcar o desmarcar equipos favoritos permanecen completamente ocultos y cualquier invocación de negocio es rechazada.

---

### Edge Cases

- **Cambio de sesión tras usar el incentivo al registro**: Si un visitante toca *"Crear cuenta o iniciar sesión"* desde **"Favoritos"** e inicia sesión como `Aficionado`, al regresar al menú principal **"Favoritos"** muestra inmediatamente su contenido real (estado vacío con accesos a explorar o sus favoritos guardados); si inicia sesión como `Organizador`, `Entrenador`, `Árbitro` o `Jugador`, el destino **"Favoritos"** desaparece automáticamente del menú inferior y el usuario permanece en una pestaña válida (`Partidos`) sin errores de índice.
- **Equipos autónomos vs. equipos inscritos en competencias**: El seguimiento de equipos debe funcionar tanto para clubes vinculados a un campeonato como para equipos registrados sin torneo asignado, preservando su identificador único, nombre, código corto y escudo circular sin requerir un identificador de competencia obligatorio.
- **Idempotencia ante toques rápidos o sincronización diferida**: Pulsar repetidamente seguir o dejar de seguir sobre el mismo equipo mientras una operación está en curso no debe crear duplicados ni estados inconsistentes al completar la respuesta.
- **Operación sin conexión o con conectividad intermitente**: Si el Aficionado autenticado sigue o deja de seguir un equipo sin conexión, el cambio se refleja inmediatamente en pantalla y en el almacenamiento local y se sincroniza automáticamente en orden al recuperar la red sin duplicar registros; si falla la descarga de la imagen del escudo del equipo por ausencia de red o enlace inválido, se muestra el escudo circular alternativo con el código corto y colores del club sin generar fallos visuales.
- **Abandono de pantalla durante carga o eliminación de cuenta**: Si el usuario navega fuera de una vista mientras la carga del directorio o de equipos favoritos sigue en curso, las respuestas tardías se descartan de forma segura sin errores de estado; al eliminar la cuenta del Aficionado, todos sus equipos favoritos se eliminan en cascada junto con competencias y jugadores seguidos.
- **Pantallas compactas, escalado de texto y accesibilidad**: En pantallas de `320×640` puntos con escala de texto al `130%`, la barra de 4 destinos, la pantalla de incentivo al registro para visitantes, las tarjetas de equipos con escudo circular y los chips sugeridos en el perfil deben renderizarse sin desbordamientos horizontales ni textos recortados de forma ilegible, respetando etiquetas accesibles en español para lectores de pantalla.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El menú de navegación inferior principal DEBE mostrar exactamente cuatro destinos en el orden **`Partidos · Favoritos · Noticias · Perfil`** tanto para usuarios con rol activo `Aficionado` autenticado como para usuarios en modo visitante o sin sesión iniciada.
- **FR-002**: El menú de navegación inferior DEBE ocultar el destino **"Favoritos"** y mostrar únicamente los tres destinos **`Partidos · Noticias · Perfil`** cuando el usuario autenticado tiene rol activo `Organizador`, `Entrenador`, `Árbitro` o `Jugador`, aplicando una transición segura hacia **`Partidos`** si cambia de sesión o estado hacia un rol distinto estando en la sección de Favoritos.
- **FR-003**: Al acceder a la pestaña **"Favoritos"** en modo visitante o sin sesión iniciada, el sistema DEBE renderizar una vista dedicada en español con un mensaje persuasivo explicando los beneficios de seguir competencias, equipos y jugadores al registrarse, y un único botón de llamado a la acción (*"Crear cuenta o iniciar sesión"*) protegido contra doble toque que navegue directamente al flujo de autenticación.
- **FR-004**: El sistema DEBE permitir exclusivamente al `Aficionado` autenticado seguir y dejar de seguir **equipos** (incluyendo equipos autónomos sin torneo asignado), integrando controles accesibles en el Directorio de Equipos, el Detalle de Equipo, las sugerencias del perfil de Aficionado y la pestaña **"Favoritos"**.
- **FR-005**: La pestaña **"Favoritos"** para un `Aficionado` autenticado DEBE organizar y mostrar de manera agrupada sus elementos seguidos por categoría: **Competencias**, **Equipos** y **Jugadores**, respetando la ordenación cronológica más reciente dentro de cada grupo.
- **FR-006**: Cada tarjeta de equipo seguido dentro de la sección **"Equipos"** de **"Favoritos"** DEBE mostrar el **escudo circular** del equipo (imagen remota o emblema circular con sus colores y código corto como respaldo cuando no exista imagen o falle su carga), el nombre del equipo, información secundaria legible, navegación con un toque hacia el Detalle de Equipo y una acción directa para dejar de seguir.
- **FR-007**: Cuando un `Aficionado` autenticado no tiene ninguna competencia, equipo ni jugador seguido, el estado vacío de **"Favoritos"** DEBE ofrecer accesos directos claros en español hacia los directorios de Competencias, Equipos y Jugadores.
- **FR-008**: El flujo de completar y actualizar el perfil del `Aficionado` DEBE incluir una sección opcional de **Equipos** sugeridos (adicional a Competencias y Jugadores sugeridos) con selección múltiple y preselección de los equipos que el usuario ya sigue, persistiendo las selecciones nuevas o removidas al guardar sin impedir completar el perfil cuando únicamente se guarda la foto de avatar obligatoria.
- **FR-009**: Si un usuario visitante o sin sesión iniciada pulsa el botón de seguir en un equipo, competencia o jugador desde cualquier directorio o pantalla de detalle, el sistema DEBE mostrar un aviso breve en español invitándolo a iniciar sesión o registrarse con un botón de acción directo (*"Iniciar sesión"*) hacia la pantalla de bienvenida/autenticación, y NO DEBE almacenar registros locales inválidos ni emitir operaciones de escritura remotas.
- **FR-010**: Para usuarios autenticados con rol activo `Organizador`, `Entrenador`, `Árbitro` o `Jugador`, el sistema DEBE ocultar completamente cualquier botón de seguir/favorito en los directorios y vistas de detalle de competencias, equipos y jugadores, y rechazar en la lógica de negocio cualquier intento de lectura mutante o escritura de favoritos.
- **FR-011**: Los equipos favoritos del `Aficionado` autenticado DEBEN unificarse dentro del mismo sistema de Favoritos que Competencias y Jugadores (admitiendo equipos autónomos y vinculados a competencias sin requerir un identificador de competencia obligatorio), persistirse de forma offline-first con almacenamiento local inmediato y sincronización automática al servidor sin duplicados por usuario y equipo, migrar de forma idempotente los equipos seguidos previamente por cada Aficionado en el sistema de alertas por torneo para mostrarlos automáticamente en **"Favoritos"**, y eliminarse en cascada al borrar la cuenta.
- **FR-012**: El sistema DEBE mantener la compatibilidad íntegra con el seguimiento de competencias y jugadores implementado previamente y asegurar control de ejecución única (single-flight) para evitar operaciones duplicadas ante pulsaciones rápidas en botones de seguir, dejar de seguir, guardado de perfil y CTA de registro.
- **FR-013**: Todas las operaciones asíncronas de carga y actualización de equipos o favoritos DEBEN descartar actualizaciones de estado de manera segura si la pantalla o controlador deja de estar activo antes de que finalicen.
- **FR-014**: Toda la interfaz introducida o modificada DEBE expresarse íntegramente en español centralizado mediante los mecanismos oficiales de localización, respetar el contraste visual y las áreas seguras del sistema, incluir descripciones semánticas para accesibilidad y renderizarse sin desbordamientos visuales en pantallas compactas (`320×640` a `130%` de escala de fuente).
- **FR-015**: El almacenamiento y consulta de equipos favoritos DEBE aplicar aislamiento estricto por propietario autenticado sin exponer datos personales sensibles ni identificadores privados de otros usuarios en mensajes de error o registros.

### Key Entities *(include if feature involves data)*

- **Visibilidad de Navegación por Sesión y Rol**: Regla que determina los destinos del menú inferior (`4` pestañas incluyendo Favoritos para `Aficionado` autenticado y para usuario visitante o sin sesión; `3` pestañas operativas sin Favoritos para `Organizador`, `Entrenador`, `Árbitro` y `Jugador`).
- **Equipo Seguido (Favorito de Equipo)**: Vínculo único e idempotente entre un `Aficionado` autenticado y un equipo registrado (autónomo o perteneciente a un torneo), compuesto por identificador del equipo, nombre del equipo, código corto, escudo visual/colores distintivos, referencia opcional al torneo y marcas temporales de creación y actualización, con aislamiento estricto por usuario y borrado en cascada al eliminar la cuenta.
- **Vista de Incentivo al Registro para Visitantes**: Estado de presentación mostrado en la pestaña Favoritos cuando no existe una sesión autenticada de rol no aficionado ni una sesión iniciada de Aficionado, que presenta la propuesta de valor en español y un llamado a la acción único hacia el flujo de autenticación.
- **Sugerencias de Equipos en Perfil de Aficionado**: Subconjunto opcional de equipos disponibles presentados al `Aficionado` autenticado durante el completado o edición de su perfil, sincronizado con el estado actual de sus favoritos antes de guardar.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de las sesiones de visitante / sin sesión y de Aficionado autenticado visualizan la pestaña **"Favoritos"** en la segunda posición del menú inferior (`Partidos · Favoritos · Noticias · Perfil`), mientras el 100% de los demás roles autenticados ven únicamente 3 pestañas sin el destino **"Favoritos"**.
- **SC-002**: Un usuario visitante que abre **"Favoritos"** alcanza el flujo de creación de cuenta o inicio de sesión en 1 toque sobre el llamado a la acción principal, con 0 escrituras de favoritos persistidas mientras permanezca como visitante.
- **SC-003**: Un Aficionado autenticado puede seguir o dejar de seguir cualquier equipo desde el Directorio de Equipos, el Detalle de Equipo o su Perfil en un único gesto (<= 1 segundo de respuesta visual local) y visualizarlo reflejado de forma consistente en la sección **"Equipos"** de **"Favoritos"** sin duplicados ante reintentos o reconexiones.
- **SC-004**: El 100% de los textos visibles de la experiencia de visitante en Favoritos, seguimiento de equipos, alertas e invitaciones se muestran en español localizado sin cadenas codificadas manualmente en vistas ni exposición de errores técnicos internos.
- **SC-005**: Todas las vistas nuevas y actualizadas (menú inferior de 4 pestañas, vista de incentivo al registro, sección de equipos en Favoritos, tarjetas en directorios/detalle y chips sugeridos en perfil) superan las verificaciones visuales a `320×640` puntos con `130%` de escala de fuente con `0` desbordamientos.
- **SC-006**: El conjunto completo de pruebas automatizadas (reglas de visibilidad, seguimiento de equipos offline/online, incentivo de registro para visitantes, prevención de doble pulsación y eliminación en cascada) alcanza una tasa de aprobación del 100% tras completar la implementación.

## Assumptions

- El flujo de bienvenida, registro e inicio de sesión existente permanece como destino único del llamado a la acción de incentivo en **"Favoritos"**.
- El catálogo global de equipos existente ya unifica equipos inscritos en torneos y equipos autónomos creados por entrenadores u organizadores; no todos los equipos cuentan con una competencia asociada al momento de ser marcados como favoritos.
- Los equipos favoritos existentes del sistema legado de alertas por torneo se migran de forma idempotente y sin duplicados al catálogo unificado de Favoritos (que integra Competencias, Equipos y Jugadores), manteniendo intactos los marcadores de alertas previos y el borrado en cascada al eliminar cuentas.
- Para el envío de sugerencias en el perfil del Aficionado se reutiliza el catálogo ya cargado en el dispositivo sin bloquear el guardado cuando la lista esté vacía.
- Se asume el idioma español para toda la experiencia del usuario final y el inglés para el código fuente, migraciones, pruebas y commits, cumpliendo la Constitución del proyecto.
