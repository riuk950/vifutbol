# Feature Specification: Notificaciones Push en Tiempo Real para Eventos Deportivos

**Feature Branch**: `080-fcm-push-notifications`  
**Created**: 2026-12-04  
**Status**: Draft  
**Input**: User description: "HU 32.1: Integración de notificaciones push en tiempo real para todos los roles de ViFutbol con la aplicación abierta, en segundo plano o cerrada, sincronizadas con la bandeja interna, con enlace directo a la pantalla destino y limpieza segura al cerrar sesión o eliminar cuenta."

## Clarifications

### Session 2026-12-04

- Q: ¿Qué alcance debe tener el componente de envío remoto de notificaciones push desde el servidor en esta entrega? → A: Integración móvil completa más almacenamiento de dispositivos en los entornos de desarrollo y producción, junto con una función/servicio de envío remoto listo para desplegar y probar contra dispositivos reales, dejando los disparadores automáticos por eventos deportivos documentados y preparados.
- Q: ¿En qué momento del flujo de usuario debe solicitarse el permiso nativo de notificaciones del sistema operativo? → A: Solicitar el permiso nativo automáticamente una sola vez cuando el usuario autenticado inicia sesión (o al reabrir la aplicación con sesión activa si aún no se ha solicitado), sin mostrar el diálogo a usuarios invitados ni insistir automáticamente si el usuario lo rechaza.
- Q: ¿Qué debe ocurrir cuando un usuario toca una notificación push pero no tiene sesión activa o su rol actual no tiene acceso al recurso indicado? → A: Respaldo seguro inmediato: si no hay sesión activa y el destino es privado (asignación de árbitro o solicitud de equipo), abrir inicio de sesión descartando el destino privado (permitiendo abrir noticias o partidos públicos normalmente); si hay sesión activa pero el recurso ya no existe o el rol no tiene acceso, abrir la pantalla principal mostrando un aviso breve en español sin errores ni pantallas duplicadas.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Registro automático, renovación y desregistro seguro del dispositivo (Priority: P1)

Como usuario autenticado de ViFutbol (`Organizador`, `Entrenador`, `Árbitro`, `Jugador` o `Aficionado`), quiero que mi dispositivo quede registrado automáticamente para recibir notificaciones push asociadas únicamente a mi cuenta cuando otorgo el permiso, se actualice si cambia el identificador del dispositivo y se desregistre de inmediato al cerrar sesión o eliminar mi cuenta.

**Why this priority**: Es la base de seguridad y privacidad del sistema de notificaciones: garantiza entrega confiable al usuario correcto y evita que otra persona que use el mismo dispositivo reciba alertas privadas de una cuenta anterior.

**Independent Test**: Se puede verificar iniciando sesión con permiso concedido para confirmar el registro del dispositivo asociado a la cuenta, simulando una renovación del identificador para comprobar su actualización automática, y cerrando sesión o eliminando la cuenta para confirmar la eliminación del registro del dispositivo.

**Acceptance Scenarios**:

1. **Given** un usuario autenticado concede el permiso de notificaciones del sistema en su dispositivo, **When** la aplicación completa la inicialización de notificaciones, **Then** el sistema obtiene el identificador push del dispositivo, lo asocia exclusivamente a la cuenta autenticada y registra la plataforma y marca temporal de actualización sin exponer el identificador completo en registros del sistema.
2. **Given** un usuario autenticado tiene su dispositivo previamente registrado, **When** el sistema operativo renueva el identificador push del dispositivo, **Then** la aplicación actualiza automáticamente el registro asociado a la cuenta sin intervención manual del usuario.
3. **Given** un usuario tiene su dispositivo registrado para recibir notificaciones, **When** cierra sesión o ejecuta la eliminación de su cuenta en cascada, **Then** el sistema elimina el registro de ese dispositivo en el almacenamiento remoto e invalida el identificador local para que el dispositivo deje de recibir notificaciones de esa cuenta (sin afectar otros dispositivos activos en caso de cierre de sesión simple).

---

### User Story 2 - Recepción en primer plano y sincronización con la bandeja interna (Priority: P1)

Como usuario de ViFutbol con la aplicación abierta, quiero recibir un aviso visual inmediato y no intrusivo cuando llega una notificación relevante (asignación de partido al árbitro, inicio o goles de equipos y jugadores favoritos, solicitudes de equipo o noticias oficiales) y ver actualizado al instante el contador de notificaciones no leídas en la campana de la barra superior.

**Why this priority**: Los usuarios activos durante jornadas deportivas necesitan enterarse en tiempo real sin perder el contexto de la pantalla actual y manteniendo una sola fuente de verdad coherente con la bandeja interna de alertas.

**Independent Test**: Se puede probar enviando una notificación push mientras la aplicación está en primer plano y verificando simultáneamente la aparición del aviso local en español, su registro en la bandeja interna y el incremento exacto en el contador de no leídas sin duplicados.

**Acceptance Scenarios**:

1. **Given** un usuario autenticado tiene la aplicación abierta en primer plano con permisos concedidos, **When** llega una notificación push en tiempo real (por ejemplo, asignación de partido para un árbitro o alerta de gol de un equipo favorito), **Then** la aplicación muestra un aviso local no intrusivo en español con título y resumen legibles.
2. **Given** llega una notificación push en primer plano, **When** la aplicación procesa el evento entrante, **Then** sincroniza la alerta con la bandeja interna de notificaciones e incrementa el contador de no leídas en la campana de la barra superior sin generar entradas duplicadas para el mismo evento.

---

### User Story 3 - Apertura y navegación directa desde segundo plano o aplicación cerrada (Priority: P1)

Como usuario de ViFutbol que recibe una notificación con la aplicación minimizada o completamente cerrada, quiero que al tocarla se abra directamente la pantalla correspondiente al evento (partido asignado, detalle de partido, competición, noticia oficial o solicitud de equipo) respetando mi sesión y rol activo.

**Why this priority**: Reduce la fricción a un solo toque para acciones críticas en tiempo real, como que un árbitro abra el acta del partido recién asignado o un aficionado consulte un gol recién anotado.

**Independent Test**: Se puede verificar tocando una notificación con datos de destino tanto desde segundo plano como con la aplicación terminada, comprobando la redirección directa a la pantalla correspondiente cuando el usuario tiene acceso válido, y un respaldo seguro cuando el recurso no existe o la sesión no está activa.

**Acceptance Scenarios**:

1. **Given** la aplicación está en segundo plano y el usuario tiene sesión activa, **When** toca una notificación push con referencia a un partido, competición, noticia oficial o solicitud de equipo, **Then** la aplicación vuelve a primer plano y navega directamente a la pantalla de detalle correspondiente.
2. **Given** la aplicación estaba completamente cerrada cuando llegó la notificación, **When** el usuario la abre tocando la notificación del sistema, **Then** la aplicación completa su arranque inicial, valida la sesión y el rol activo, y redirige automáticamente a la pantalla destino indicada en la notificación.
3. **Given** el usuario toca una notificación pero no tiene sesión activa y el destino es privado (asignación de árbitro o solicitud de equipo), **When** se procesa la apertura, **Then** la aplicación abre la pantalla de inicio de sesión descartando el destino privado (mientras que noticias o partidos públicos pueden abrirse normalmente); si sí tiene sesión activa pero el recurso ya no existe o su rol no tiene acceso, la aplicación abre la pantalla principal mostrando un aviso breve en español sin cierres inesperados ni pantallas duplicadas.

---

### User Story 4 - Operación resiliente sin permiso del sistema y ante pérdida de conexión (Priority: P2)

Como usuario de ViFutbol que decide no activar notificaciones del sistema o que navega con conectividad intermitente en una cancha, quiero que la aplicación siga funcionando con normalidad manteniendo las alertas internas disponibles y sincronizando cambios de registro del dispositivo cuando vuelva la conexión.

**Why this priority**: En entornos móviles deportivos es frecuente rechazar permisos o sufrir cortes de señal; las notificaciones push deben enriquecer la experiencia sin degradar ni bloquear el resto de la aplicación.

**Independent Test**: Se puede validar rechazando o revocando el permiso de notificaciones del sistema operativo y operando sin conexión a internet, comprobando que no aparezcan errores bloqueantes, que la bandeja interna siga accesible y que el registro/desregistro pendiente se complete al restablecer la red.

**Acceptance Scenarios**:

1. **Given** el usuario rechaza el diálogo nativo de permiso de notificaciones o lo revoca posteriormente desde los ajustes del dispositivo, **When** navega e interactúa con ViFutbol, **Then** la aplicación opera normalmente sin errores bloqueantes ni solicitudes repetitivas intrusivas y mantiene visibles las alertas en la campana interna.
2. **Given** el dispositivo pierde conexión temporalmente durante el inicio de sesión, renovación de identificador o cierre de sesión, **When** falla la sincronización remota del registro del dispositivo, **Then** la operación principal del usuario (entrar o salir de la app) no se bloquea y el sistema reintenta o concilia el estado del dispositivo al recuperar conectividad.

---

### Edge Cases

- **Cambio de cuenta en el mismo dispositivo**: Si el Usuario A cierra sesión y el Usuario B inicia sesión en el mismo teléfono, el dispositivo debe desvincularse del Usuario A antes de vincularse al Usuario B para garantizar cero notificaciones cruzadas.
- **Múltiples dispositivos de un mismo usuario**: Si un usuario inicia sesión en dos teléfonos y cierra sesión en uno, solo debe eliminarse el registro del dispositivo donde cerró sesión, manteniendo activas las notificaciones en el segundo dispositivo; en cambio, la eliminación de cuenta en cascada debe eliminar los registros de todos sus dispositivos.
- **Usuarios invitados (sin sesión)**: Un visitante no autenticado no debe registrar su dispositivo vinculado a cuentas personales ni recibir notificaciones privadas de roles operativos.
- **Notificaciones duplicadas**: Si un mismo evento llega tanto por notificación push como por actualización de la bandeja interna, debe deduplicarse por identificador de evento para que el contador y la lista no muestren duplicados.
- **Payload incompleto o desconocido**: Si una notificación llega sin destino reconocible o con datos incompletos, al tocarla la aplicación debe abrirse normalmente en su pantalla principal y mostrar la bandeja de notificaciones sin fallar.
- **Interrupciones y recreación de pantalla**: Si el usuario toca una notificación repetidamente o la pantalla se recrea durante la transición, la navegación destino no debe apilar pantallas duplicadas.
- **Privacidad en registros**: Ningún identificador de dispositivo ni dato privado de notificación debe imprimirse completo en los registros de diagnóstico ni en mensajes de error visibles al usuario.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: El sistema DEBE solicitar el permiso nativo de notificaciones automáticamente una sola vez al completarse el inicio de sesión de un usuario autenticado (o al reabrir la aplicación con sesión activa si aún no se ha solicitado), omitiendo la solicitud para usuarios invitados, sin insistir automáticamente tras un rechazo y sin bloquear el uso de la aplicación si el permiso es denegado o revocado.
- **FR-002**: Cuando el usuario autenticado otorgue el permiso, el sistema DEBE obtener el identificador push único del dispositivo y persistirlo remotamente asociado exclusivamente a la cuenta autenticada, junto con la plataforma y la fecha de última actualización.
- **FR-003**: El acceso de lectura, creación, actualización y eliminación de registros de dispositivos DEBE restringirse estrictamente al propietario de la cuenta autenticada, impidiendo que un usuario consulte o modifique dispositivos de otra cuenta.
- **FR-004**: El sistema DEBE escuchar renovaciones automáticas del identificador push del dispositivo y actualizar de forma transparente el registro remoto correspondiente sin duplicar entradas para el mismo dispositivo.
- **FR-005**: Al cerrar sesión, el sistema DEBE eliminar el registro remoto del dispositivo actual e invalidar su identificador push local; al eliminar la cuenta en cascada, DEBE eliminarse automáticamente la totalidad de registros de dispositivos asociados a dicha cuenta.
- **FR-006**: Cuando la aplicación esté en primer plano y reciba una notificación push, el sistema DEBE mostrar un aviso local no intrusivo en español con soporte de alta prioridad y sincronizar el evento con la bandeja interna de alertas y el contador de no leídas de la barra superior.
- **FR-007**: El sistema DEBE deduplicar notificaciones provenientes de canales remotos y de la bandeja interna para evitar alertas repetidas o contadores inflados ante un mismo evento deportivo.
- **FR-008**: Cuando el usuario toque una notificación push recibida con la aplicación en segundo plano, el sistema DEBE traer la aplicación a primer plano y navegar directamente a la pantalla del recurso indicado (partido asignado, detalle de partido, competición, noticia oficial o solicitud de equipo).
- **FR-009**: Cuando el usuario abra la aplicación tocando una notificación recibida mientras la aplicación estaba completamente cerrada, el sistema DEBE conservar el destino durante el arranque inicial y ejecutar la navegación directa una vez resueltos la sesión y el rol activo.
- **FR-010**: La navegación iniciada desde notificaciones DEBE validar la existencia del recurso, la autenticación y los permisos del rol activo: si no hay sesión activa y el destino es privado (asignación de árbitro o solicitud de equipo), DEBE abrir la pantalla de inicio de sesión descartando el destino privado (permitiendo abrir recursos públicos como partidos o noticias); si hay sesión activa pero el recurso no existe o el rol no tiene acceso, DEBE abrir la pantalla principal con un aviso breve en español sin cierres inesperados ni pantallas duplicadas.
- **FR-011**: El sistema DEBE operar de forma resiliente ante falta de permisos o pérdida de conectividad, sin bloquear inicios ni cierres de sesión y manteniendo plenamente funcional la bandeja interna de alertas.
- **FR-012**: El sistema DEBE redactar u omitir identificadores push completos en todos los registros de diagnóstico y mensajes de error, y DEBE incluir una función o servicio de envío remoto listo para desplegar y probar hacia dispositivos registrados (con contrato y guía operativa de los disparadores de eventos deportivos prioritarios: asignación de partidos al árbitro, eventos de favoritos, solicitudes de equipo y noticias oficiales).

### Key Entities *(include if feature involves data)*

- **Registro de Dispositivo para Notificaciones**: Vincula una cuenta de usuario autenticada con un dispositivo móvil específico; contiene identificador único del registro, referencia a la cuenta propietaria, identificador push del dispositivo, plataforma del sistema operativo y marca temporal de creación/actualización. Se elimina en cascada si se elimina la cuenta.
- **Notificación Push Recibida**: Representa un aviso en tiempo real con identificador de evento (para deduplicación), título y cuerpo en español, tipo de evento deportivo, referencia opcional al recurso destino y estado de lectura sincronizado con la bandeja interna.
- **Destino de Navegación de Notificación**: Contrato estructurado que mapea el tipo de evento y su identificador de entidad (partido, competición, noticia o solicitud de equipo) hacia una ruta interna segura validada contra el rol activo.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de los usuarios autenticados que otorgan el permiso de notificaciones quedan con su dispositivo registrado y actualizado automáticamente en menos de 5 segundos tras iniciar sesión o renovarse el identificador del dispositivo.
- **SC-002**: El 100% de las notificaciones recibidas con la aplicación en primer plano muestran aviso local en español y reflejan la alerta sincronizada en la bandeja interna en menos de 2 segundos, con 0 alertas duplicadas para un mismo evento.
- **SC-003**: El 100% de las notificaciones con destino válido tocadas desde segundo plano o aplicación cerrada navegan directamente a la pantalla correspondiente en 1 solo toque tras la apertura, con 0 cierres inesperados ante destinos inválidos o expirados.
- **SC-004**: El 100% de los cierres de sesión y eliminaciones de cuenta en cascada eliminan el registro push del dispositivo en menos de 3 segundos (o lo invalidan localmente y concilian al reconectar), garantizando 0 notificaciones entregadas a una cuenta distinta en el mismo dispositivo.
- **SC-005**: El 100% de los flujos principales de la aplicación permanecen completamente utilizables sin errores bloqueantes cuando el usuario deniega o revoca el permiso de notificaciones del sistema o pierde conexión temporalmente.
- **SC-006**: 0 identificadores push completos aparecen en registros de diagnóstico, consola o mensajes de error visibles para el usuario.

## Assumptions

- La infraestructura móvil ya cuenta con la configuración base del proyecto de mensajería y soporte multi-entorno (desarrollo y producción aislados), por lo que el registro de dispositivos respetará el aislamiento entre entornos de desarrollo y producción.
- La bandeja interna de alertas en la barra superior ya existe en la aplicación y se integrará como destino sincronizado de los avisos push en lugar de crear una segunda bandeja separada.
- La solicitud del permiso nativo de notificaciones se presenta automáticamente una sola vez al usuario autenticado tras iniciar sesión (o al reabrir la aplicación con sesión activa si aún no se ha decidido), sin mostrar diálogos a visitantes invitados ni repetir solicitudes automáticas tras rechazo.
- El alcance de servidor en esta entrega incluye el almacenamiento de dispositivos aislados para desarrollo y producción y una función/servicio de envío remoto listo para desplegar y probar contra dispositivos reales, dejando la automatización completa de disparadores por cada evento deportivo documentada y lista para conectarse.
