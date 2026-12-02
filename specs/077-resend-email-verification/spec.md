# Feature Specification: Validación y Verificación de Correo Electrónico con Resend en Registro

**Feature Branch**: `077-resend-email-verification`  
**Created**: 2026-12-02  
**Status**: Draft  
**Input**: User description: `"/speckit-specify de Notion HU 31.2 en curso"` — Notion **[Épica 31] HU 31.2: Integración con Resend para Validación y Verificación de Correo en Registro** (`4298442e-3f49-8187-a13e-c98264f982a8`)

## Clarifications

### Session 2026-12-02

- Q: ¿Cómo debe completar el usuario la confirmación de su correo electrónico una vez reciba el mensaje de Resend en su bandeja de entrada? → A: Opción A — Flujo híbrido: el correo en español enviado por Resend incluye tanto el enlace de confirmación (con retorno automático a ViFutbol mediante enlace profundo) como un código numérico de 6 dígitos que el usuario puede ingresar directamente en la pantalla de verificación pendiente.
- Q: ¿Ya cuentas con un dominio verificado y una clave de envío (API Key) activa en Resend listos para configurarse en el servidor durante esta implementación, o debemos dejar la configuración del servidor preparada para inyectar tus credenciales cuando estén listas? → A: Opción A — Dominio verificado y clave activa de Resend listos hoy; configurar y activar el envío real y la confirmación obligatoria en el servidor durante esta implementación (inyectando la clave exclusivamente en el servidor fuera del repositorio y del cliente móvil).
- Q: Dado que los entornos de desarrollo (`vifutboldev`) y producción (`vifutbolprod`) comparten el mismo servidor base de autenticación, ¿la confirmación obligatoria de correo vía Resend debe aplicar para los registros manuales en ambos entornos? → A: Opción A — Sí, aplicar confirmación obligatoria con Resend en ambos entornos (`vifutboldev` y `vifutbolprod`) sobre la instancia compartida de autenticación, manteniendo las pruebas automatizadas locales 100% aisladas sin enviar correos reales.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Registro con correo electrónico y envío obligatorio de verificación en español (Priority: P1)

Como usuario nuevo que se registra en ViFutbol con su nombre, correo electrónico y contraseña, quiero que el sistema exija la confirmación de mi correo enviándome un mensaje real en español mediante **Resend** desde el remitente oficial de la plataforma y me muestre una pantalla clara de verificación pendiente, para validar que mi dirección de correo es auténtica y evitar cuentas falsas o spam.

**Why this priority**: Es la piedra angular de la historia: sin el envío obligatorio de verificación real por **Resend** y la transición a un estado claro de espera de confirmación, los usuarios podrían ingresar con correos inexistentes o quedar bloqueados sin instrucciones en español.

**Independent Test**: Se verifica de forma independiente diligenciando el formulario de creación de cuenta con un correo válido en el flujo de registro, comprobando que la cuenta queda pendiente de confirmación sin otorgar sesión autenticada completa, que **Resend** despacha el correo en español con identidad de ViFutbol y que la pantalla muestra las instrucciones con el correo destinatario visible.

**Acceptance Scenarios**:

1. **Given** una persona nueva que diligencia nombre completo válido, dirección de correo electrónico válida y contraseña en el formulario de creación de cuenta, **When** presiona la acción principal de crear cuenta, **Then** la cuenta se crea en estado pendiente de verificación, no se otorga acceso completo a funcionalidades autenticadas y el sistema solicita confirmación por correo.
2. **Given** una solicitud válida de registro en entorno productivo, **When** se dispara el correo transaccional de bienvenida y confirmación, **Then** **Resend** envía el mensaje desde el dominio verificado y remitente oficial de ViFutbol, redactado íntegramente en español con la identidad de la plataforma.
3. **Given** que el envío de verificación se completó sin sesión confirmada, **When** el usuario permanece en la interfaz de autenticación, **Then** visualiza una vista dedicada de verificación pendiente en español que muestra claramente la dirección de correo registrada, indica revisar bandeja de entrada o correo no deseado, ofrece el campo para ingresar el código numérico de 6 dígitos con acción de confirmación y expone la acción de reenvío.

---

### User Story 2 - Bloqueo de inicio de sesión con correo sin verificar y acceso directo al reenvío (Priority: P1)

Como usuario registrado cuyo correo aún no ha sido confirmado, quiero que al intentar iniciar sesión con mi correo y contraseña el sistema bloquee el ingreso con un mensaje claro en español y me ofrezca directamente reenviar el correo de verificación, para comprender por qué no puedo entrar y completar la validación sin trabas.

**Why this priority**: Un usuario que cerró la aplicación antes de confirmar su correo volverá por la pantalla de inicio de sesión; si recibe un error genérico o no tiene acceso rápido al reenvío, abandonará el registro.

**Independent Test**: Se verifica intentando iniciar sesión con credenciales válidas de una cuenta aún no verificada, comprobando el rechazo inmediato del acceso, la presentación del mensaje específico en español solicitando confirmar el correo y la disponibilidad directa del flujo o botón para reenviar la verificación conservando el correo digitado.

**Acceptance Scenarios**:

1. **Given** una cuenta creada por correo y contraseña que todavía no ha completado la confirmación de correo, **When** el usuario ingresa sus credenciales válidas en inicio de sesión, **Then** el sistema deniega el acceso autenticado completo y presenta un mensaje claro en español explicando que debe confirmar su dirección de correo antes de ingresar.
2. **Given** el rechazo de inicio de sesión por correo no confirmado, **When** el usuario lee el aviso en pantalla, **Then** dispone de una acción directa para abrir o ejecutar el reenvío de verificación sobre ese mismo correo sin tener que registrarse de nuevo ni volver a digitar toda su información.

---

### User Story 3 - Reenvío de correo de verificación con enfriamiento (60 segundos) y protección contra envíos repetidos (Priority: P1)

Como usuario que no encuentra o no recibió el correo de confirmación inicial, quiero disponer de una acción de **"Reenviar correo de verificación"** protegida contra pulsaciones múltiples y con un temporizador de enfriamiento de 60 segundos, para recibir un nuevo enlace o código cuando sea necesario sin generar envíos duplicados ni superar límites de envío.

**Why this priority**: Previene abuso de cuota transaccional, confusión por múltiples correos compitiendo en bandeja de entrada y fallos por pulsaciones impacientes en dispositivos móviles.

**Independent Test**: Se verifica en la vista de verificación pendiente pulsando "Reenviar correo de verificación" (incluyendo doble toque rápido y salida temporal al cliente de correo durante la espera), confirmando un único envío remoto por solicitud, cuenta regresiva de 60 segundos basada en reloj real, botón deshabilitado durante el conteo y reactivación automática al llegar a cero.

**Acceptance Scenarios**:

1. **Given** que el usuario se encuentra en la pantalla de verificación pendiente con el reenvío habilitado, **When** pulsa **"Reenviar correo de verificación"** (incluso con toques repetidos en el mismo segundo), **Then** se realiza exactamente una solicitud de reenvío vía **Resend**, el botón queda inhabilitado mientras procesa y al completarse inicia un temporizador visible de enfriamiento de **60 segundos**.
2. **Given** un temporizador de enfriamiento activo de 60 segundos, **When** el usuario cambia temporalmente a su aplicación de correo electrónico y regresa antes de cumplirse los 60 segundos, **Then** el tiempo restante se recalcula según el reloj real transcurrido y solo vuelve a habilitar el botón al completar los 60 segundos.
3. **Given** que el dispositivo está sin conexión a internet al intentar reenviar, **When** el usuario pulsa **"Reenviar correo de verificación"**, **Then** recibe un aviso claro en español de ausencia de conexión sin activar falsamente el enfriamiento de 60 segundos ni consumir envíos.

---

### User Story 4 - Confirmación exitosa del correo, acceso completo y correos transaccionales en español (Priority: P1)

Como usuario de ViFutbol que recibe el correo enviado por **Resend**, quiero completar la confirmación de mi dirección y acceder a mi selección de rol o al panel principal correspondiente (así como recibir en español el correo de restablecimiento de contraseña cuando lo necesite), para tener una experiencia fluida y confiable en mi idioma desde el primer acceso.

**Why this priority**: Cierra el ciclo completo de alta verificada y garantiza consistencia idiomática en los correos críticos de cuenta.

**Independent Test**: Se verifica confirmando una cuenta recién registrada mediante el enlace o código emitido por **Resend** e iniciando sesión (o regresando a la aplicación), comprobando la concesión de sesión autenticada completa, redirección al flujo de rol pendiente o panel principal, y recepción de correos de confirmación y restablecimiento en español correcto.

**Acceptance Scenarios**:

1. **Given** un usuario que recibe el correo de confirmación enviado por **Resend**, **When** toca el enlace de confirmación (regresando automáticamente a ViFutbol mediante enlace profundo) o ingresa el código numérico de 6 dígitos en la vista de verificación pendiente y confirma, **Then** el sistema valida la sesión autenticada completa y lo dirige automáticamente a la selección/completado de rol o al panel principal según el estado de su perfil.
2. **Given** un usuario registrado que solicita restablecer su contraseña o confirmar su correo, **When** **Resend** emite cualquiera de las dos comunicaciones transaccionales, **Then** el asunto, contenido y llamado a la acción llegan en español correcto con la identidad oficial de ViFutbol y sin textos residuales en inglés.

---

### Edge Cases

- ¿Qué ocurre si el usuario escribe mal su correo al registrarse y queda en la vista de verificación pendiente? Debe poder regresar o corregir su dirección de correo de forma limpia sin quedar atrapado en un estado bloqueante.
- ¿Qué sucede si el enlace o código de verificación recibido expiró o ya fue utilizado? El sistema debe informar en español claro que la verificación caducó o no es válida e invitarlo a solicitar un nuevo correo de confirmación desde la app.
- ¿Qué ocurre si el proveedor de correo rechaza temporalmente un reenvío por límite de frecuencia (*rate limit*)? La aplicación debe mostrar un mensaje amigable en español pidiendo esperar unos instantes, sin exponer trazas técnicas, tokens ni respuestas crudas del servidor.
- ¿Qué pasa si se producen interrupciones móviles (cambio a la app de correo, rotación o paso a segundo plano) mientras está abierta la vista de verificación pendiente o corre el temporizador de 60 segundos? Debe conservar el correo pendiente visible y el cálculo exacto del enfriamiento restante hasta que finalice o el usuario cancele voluntariamente.
- ¿Cómo se comporta la interfaz en pantallas móviles compactas (`320×640`) con escalado tipográfico de accesibilidad al `130%`? Todos los textos, botones y el contador de enfriamiento deben permanecer legibles, sin desbordamientos horizontales ni verticales, manteniendo áreas táctiles mínimas de `44×44` puntos y contraste accesible.
- ¿Qué garantías existen sobre credenciales y tokens? Las llaves de autenticación del servicio **Resend** jamás deben incluirse en archivos accesibles por el cliente móvil ni versionarse en el repositorio, y los enlaces o tokens de confirmación nunca deben imprimirse en registros locales del dispositivo (*logs*).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: La plataforma servidor en entorno productivo MUST integrarse y activarse en vivo durante esta entrega con **Resend** mediante un dominio verificado (con registros de autenticación de correo válidos para entrega confiable) y remitente oficial de ViFutbol, almacenando la clave secreta de **Resend** exclusivamente en la configuración protegida del servidor (`0` exposición en cliente o repositorio).
- **FR-002**: El registro manual por correo y contraseña en el servidor compartido (`vifutbolprod` y `vifutboldev`) MUST requerir confirmación obligatoria de la dirección de correo electrónico antes de otorgar sesión autenticada completa (`0` acceso autenticado sin verificación confirmada), manteniendo las pruebas automatizadas locales 100% aisladas sin envíos reales.
- **FR-003**: Las comunicaciones transaccionales de confirmación de cuenta y restablecimiento de contraseña enviadas vía **Resend** MUST presentarse íntegramente en español con asunto, cuerpo, llamado a la acción claros bajo la identidad de ViFutbol y, para confirmación de registro, incluir tanto el enlace de verificación directo (compatible con enlace profundo hacia la app) como el código numérico de 6 dígitos.
- **FR-004**: Cuando una solicitud de creación de cuenta concluye en estado pendiente de confirmación, la aplicación MUST mostrar en español una vista dedicada de verificación pendiente indicando la dirección de correo registrada, instrucciones claras para confirmar por enlace en bandeja de entrada/correo no deseado o ingresando el código de 6 dígitos en un campo protegido con envío *single-flight*, y acceso directo al reenvío.
- **FR-005**: Cuando un usuario con correo aún no verificado intenta iniciar sesión con sus credenciales, el sistema MUST impedir el acceso, mostrar un mensaje claro en español informando que el correo requiere verificación y ofrecer acceso inmediato a la opción de reenvío para ese correo.
- **FR-006**: La aplicación MUST ofrecer la operación de **"Reenviar correo de verificación"** con bloqueo *single-flight* durante la petición remota y un período de enfriamiento obligatorio de **60 segundos** medido sobre reloj real (*wall-clock*) tras cada envío exitoso, mostrando el conteo regresivo restante en español.
- **FR-007**: Al completar la verificación del correo emitido por **Resend** —ya sea abriendo el enlace profundo en el dispositivo o validando el código numérico de 6 dígitos en la pantalla de verificación pendiente—, el sistema MUST activar la sesión autenticada completa del usuario y redirigirlo automáticamente al flujo de incorporación de rol pendiente o al panel principal correspondiente dentro de su entorno aislado (`vifutbolprod` o `vifutboldev`).
- **FR-008**: La aplicación MUST presentar mensajes de error específicos y comprensibles en español ante ausencia de conexión a internet, exceso de frecuencia en reenvíos, enlace o código expirado/inválido y credenciales erróneas, sin mostrar mensajes técnicos crudos ni detalles internos del servidor.
- **FR-009**: Si un intento de reenvío falla por falta de conectividad a internet o error transitorio antes de aceptarse el envío, la interfaz MUST informar el problema sin activar el bloqueo artificial de 60 segundos, permitiendo reintentar una vez restablecida la red.
- **FR-010**: Desde la vista de verificación pendiente, el usuario MUST poder salir o volver al formulario de autenticación (ej. para corregir un correo mal escrito o iniciar sesión tras confirmar) sin dejar sesiones parciales ni corrupción de estado local.
- **FR-011**: Todos los textos visibles de la experiencia de verificación (pantallas, botones, avisos, errores y conteo regresivo) MUST estar redactados en español natural y centralizados en el sistema de localización de la plataforma.
- **FR-012**: La interfaz de verificación pendiente y sus acciones deben renderizarse sin desbordamientos en vista móvil compacta (`320×640`) con escalado tipográfico al `130%`, garantizando áreas táctiles de al menos `44×44` puntos y contraste claro.
- **FR-013**: Ninguna clave privada, contraseña de correo ni token de confirmación MUST aparecer en archivos de configuración pública del cliente, mensajes de interfaz ni registros de diagnóstico del dispositivo (*logs*).
- **FR-014**: Toda la funcionalidad de verificación de correo con **Resend** MUST respetar íntegramente la separación lógica de cuentas entre `vifutboldev` y `vifutbolprod` garantizando que las altas pendientes y confirmadas persistan únicamente en su entorno correspondiente.

### Key Entities

- **Estado de Verificación Pendiente**: Representación temporal en el flujo de autenticación que conserva la dirección de correo pendiente de confirmar, el tipo de origen (registro nuevo o intento de ingreso bloqueado) y la marca de tiempo de referencia para calcular el enfriamiento restante de 60 segundos.
- **Correo Transaccional de Verificación**: Comunicación oficial enviada por **Resend** desde el remitente verificado de ViFutbol que contiene las instrucciones en español, el enlace de confirmación compatible con apertura directa en la app y el código numérico de 6 dígitos de un solo uso para confirmar la titularidad del correo electrónico.
- **Configuración Segura de Envío de Correo**: Conjunto de parámetros alojados exclusivamente en el servidor remoto que vinculan el dominio verificado, remitente oficial, secreto de autenticación ante **Resend**, idioma de plantillas y política de confirmación obligatoria antes de autenticar.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de los nuevos registros manuales por correo y contraseña (`vifutbolprod` y `vifutboldev`) genera una cuenta pendiente sin sesión autenticada prematura, dispara un correo real en español vía **Resend** desde el dominio verificado y muestra la vista de verificación pendiente con el correo destinatario.
- **SC-002**: El 100% de los intentos de inicio de sesión con correo sin verificar es bloqueado mostrando el mensaje específico en español con acceso directo al reenvío, y el 100% de los intentos posteriores a la confirmación accede exitosamente a su flujo de rol o panel principal en su entorno correspondiente.
- **SC-003**: El mecanismo de reenvío garantiza exactamente `1` envío remoto por solicitud (*single-flight*), mantiene un bloqueo preciso de **60 segundos** medido por reloj real incluso tras pasar a segundo plano y registra `0` envíos duplicados por doble toque.
- **SC-004**: El 100% de las pantallas y mensajes del flujo de verificación pasa las validaciones de visualización en pantalla compacta (`320×640` a `130%` de escala de texto) con `0` desbordamientos y áreas táctiles ≥ `44×44` puntos.
- **SC-005**: Se verifica `0` exposición de la clave de **Resend**, contraseñas o enlaces/tokens de verificación en archivos rastreados de repositorio, configuración cliente o registros del dispositivo.
- **SC-006**: El 100% de las pruebas automatizadas asociadas (flujo de registro pendiente, bloqueo por correo sin confirmar, reenvío con enfriamiento de 60 s y comportamiento de interfaz) y validaciones de calidad se ejecutan con éxito y `0` regresiones.

## Assumptions

- El dominio propio que enviará los correos oficiales de ViFutbol y la cuenta activa de **Resend** (junto con el acceso para validar registros DNS SPF, DKIM y DMARC y generar la clave de **Resend**) son provistos externamente por el operador de la plataforma y nunca se almacenan en el repositorio.
- Quedan fuera del alcance de esta historia el inicio de sesión federado con Google (HU 31.3) y el flujo automatizado de compilación/despliegue continuo en rama de producción (HU 31.4).
- Al compartir una única capa base de autenticación, la confirmación obligatoria de correo vía **Resend** aplica de forma uniforme para los registros manuales en `vifutboldev` y `vifutbolprod`, lo que permite validar en vivo el flujo completo antes de publicar en producción mientras las suites automatizadas permanecen aisladas.
