# Feature Specification: Inicio de Sesión y Registro con Cuenta de Google

**Feature Branch**: `078-google-firebase-auth`  
**Created**: 2026-12-02  
**Status**: Draft  
**Input**: User description: "HU 31.3: Inicio de Sesión con Google a través de autenticación federada para acceso rápido, seguro y sincronizado con el perfil y rol del usuario en ViFutbol."

## Clarifications

### Session 2026-12-02

- Q: ¿Ya cuentas con el proyecto de Firebase y credenciales de Google listos para activar el inicio de sesión con Google en vivo durante esta entrega? → A: Opción A — Activación en vivo durante esta entrega en la aplicación móvil y en el servicio central de autenticación, manteniendo aislamiento de credenciales entre desarrollo y producción y pruebas automatizadas 100% aisladas.
- Q: ¿Cómo debe comportarse el sistema si un usuario intenta iniciar sesión con Google usando un correo que ya tiene una cuenta registrada previamente por correo y contraseña en ViFutbol? → A: Opción A — Vincular automáticamente la identidad de Google a la cuenta existente preservando su rol activo, perfil e historial deportivo, marcando el correo como verificado si estaba pendiente.
- Q: Cuando un usuario nuevo ingresa por primera vez con Google, ¿debe ViFutbol adoptar automáticamente la foto de perfil de Google como avatar inicial editable o precargar únicamente su nombre y correo? → A: Opción A — Precargar nombre completo, correo verificado y adoptar automáticamente la foto de perfil de Google como avatar inicial editable luego por el usuario (con respaldo por defecto si Google no entrega foto).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Registro e inicio de sesión con Google para usuario nuevo (Priority: P1)

Como usuario nuevo de ViFutbol que aún no tiene cuenta en la plataforma, quiero presionar **"Continuar con Google"** en la pantalla de acceso y seleccionar mi cuenta de Google para registrarme automáticamente con mi nombre y correo verificados y pasar de inmediato a elegir mi rol deportivo sin crear ni recordar otra contraseña.

**Why this priority**: Reduce drásticamente la fricción de registro inicial en dispositivos móviles y garantiza correos verificados de origen, habilitando el MVP completo de autenticación federada.

**Independent Test**: Se puede probar de forma aislada iniciando desde un dispositivo sin sesión activa con conectividad habilitada, tocando **"Continuar con Google"**, seleccionando una cuenta sin perfil previo en ViFutbol y verificando que se cree la cuenta, se precarguen nombre y correo (y foto inicial si existe), y se muestre la selección de rol deportivo con protección anti doble pulsación.

**Acceptance Scenarios**:

1. **Given** un usuario sin sesión activa en la pantalla de bienvenida con conexión a internet estable, **When** toca el botón **"Continuar con Google"**, **Then** la acción muestra estado de carga bloqueando pulsaciones repetidas mientras se presenta el selector de cuentas de Google.
2. **Given** el usuario selecciona una cuenta de Google nueva en ViFutbol, **When** el proveedor de identidad confirma la autenticación federada y el sistema sincroniza la cuenta en la plataforma, **Then** se crea su perfil inicial con el correo verificado, nombre completo y foto de perfil inicial (si está disponible), con el estado de selección de rol pendiente.
3. **Given** la sesión unificada del usuario nuevo queda creada, **When** finaliza la sincronización inicial, **Then** la aplicación redirige automáticamente a la pantalla de selección de rol deportivo sin exigir verificación adicional de correo.

---

### User Story 2 - Acceso directo de usuario recurrente con cuenta de Google (Priority: P1)

Como usuario recurrente que ya eligió su rol deportivo en ViFutbol utilizando su cuenta de Google, quiero presionar **"Continuar con Google"** al volver a ingresar para recuperar mi perfil, rol activo y roles autorizados sin tener que repetir el onboarding.

**Why this priority**: Garantiza continuidad operativa entre reinstalaciones, cierres de sesión o cambios de dispositivo manteniendo intacta la identidad y permisos deportivos del usuario.

**Independent Test**: Se puede verificar iniciando sesión con una cuenta de Google que ya tiene perfil completo y rol asignado en la plataforma, comprobando que la sesión se hidrata con su rol activo previo y entra directo al panel principal de la aplicación.

**Acceptance Scenarios**:

1. **Given** un usuario cuya cuenta de Google ya completó previamente la selección de rol deportivo, **When** presiona **"Continuar con Google"** y confirma su cuenta, **Then** el sistema recupera su perfil persistido, su rol activo y sus roles autorizados sin duplicar el registro.
2. **Given** el perfil y rol activo fueron hidratados correctamente, **When** concluye el inicio de sesión, **Then** el usuario accede directamente al panel principal correspondiente a su rol activo.

---

### User Story 3 - Manejo resiliente de cancelación, falta de conexión y errores (Priority: P1)

Como usuario móvil con conectividad variable o que decide cancelar el selector de cuentas de Google, quiero recibir respuesta clara en español ante falta de conexión o fallos temporales, y que cancelar el selector regrese a la pantalla de acceso sin mensajes alarmantes ni estados colgados.

**Why this priority**: En entornos móviles reales en canchas deportivas es común cancelar el selector de cuentas, perder señal o pulsar dos veces seguidas; un flujo mal gestionado deja la pantalla bloqueada o confunde al usuario.

**Independent Test**: Se puede probar independientemente (a) cancelando el diálogo selector de Google, (b) tocando **"Continuar con Google"** en modo sin conexión, y (c) simulando una interrupción de red tras elegir cuenta, verificando recuperación visual inmediata y mensajes claros en español.

**Acceptance Scenarios**:

1. **Given** el usuario presionó **"Continuar con Google"** y se abrió el selector de cuentas, **When** cierra o cancela manualmente el selector sin elegir cuenta, **Then** el indicador de carga desaparece en menos de 1 segundo, el usuario permanece en la pantalla de acceso con sus borradores previos intactos y no se muestra un mensaje de error crítico.
2. **Given** el dispositivo se encuentra sin conexión a internet, **When** el usuario presiona **"Continuar con Google"**, **Then** el sistema aborta la operación antes de invocar al selector remoto, muestra un mensaje claro en español indicando que se requiere conexión a internet y no incrementa contadores de bloqueo por fuerza bruta.
3. **Given** ocurre un fallo temporal de red, una respuesta expirada o un error de configuración del proveedor, **When** falla el intercambio de credenciales, **Then** la pantalla recupera el estado interactivo normal, presenta un mensaje comprensible en español sin datos técnicos sensibles y permite reintentar de forma segura.

---

### User Story 4 - Cierre de sesión y eliminación de cuenta coherentes con cambio de cuenta Google (Priority: P1)

Como usuario autenticado con Google, quiero que al cerrar sesión o eliminar mi cuenta se revoque también la sesión recordada del selector de Google, para poder elegir otra cuenta de Google distinta la próxima vez que ingrese.

**Why this priority**: Evita que el selector quede atado de forma silenciosa a la última cuenta utilizada cuando un entrenador, jugador u organizador comparte dispositivo o cambia de correo personal/institucional.

**Independent Test**: Se puede probar autenticándose con Google, ejecutando cierre de sesión desde el perfil (o eliminación permanente de cuenta) y pulsando nuevamente **"Continuar con Google"** para confirmar que el sistema exige volver a elegir cuenta.

**Acceptance Scenarios**:

1. **Given** un usuario autenticado mediante cuenta de Google, **When** ejecuta la acción de cerrar sesión desde la aplicación, **Then** el sistema limpia de manera coordinada la sesión local en caché, la sesión central de la plataforma y la sesión federada de Google.
2. **Given** el usuario cerró sesión tras ingresar con Google, **When** regresa a la pantalla de bienvenida y toca **"Continuar con Google"**, **Then** vuelve a mostrarse la selección de cuenta en lugar de reautenticar automáticamente la cuenta anterior sin confirmación.
3. **Given** el usuario confirma la eliminación permanente de su cuenta vinculada a Google, **When** concluye el borrado en cascada, **Then** también se revoca su sesión federada y no quedan credenciales ni sesiones residuales activas en el dispositivo.

---

### Edge Cases

- **Correo preexistente registrado por contraseña**: Si el usuario se registró antes con correo y contraseña (confirmado o pendiente de verificación) e inicia sesión con Google usando exactamente el mismo correo, el sistema DEBE asociar automáticamente esa identidad sin duplicar cuentas ni sobrescribir el rol deportivo o historial existente, marcando el correo como verificado si estaba pendiente.
- **Segundo plano durante el selector externo**: Si el usuario cambia de aplicación mientras el selector de cuentas está abierto y regresa minutos después (o el sistema operativo cierra el diálogo), la aplicación debe recuperar un estado consistente sin quedarse en carga infinita.
- **Cuenta de Google sin nombre público o sin foto de perfil**: Si la cuenta seleccionada no provee foto o tiene nombre vacío, el sistema debe aplicar un respaldo seguro derivado del correo o nombre genérico de usuario y un avatar por defecto.
- **Pulsación rápida simultánea (*double-tap*) o cruce de acciones**: Si el usuario pulsa repetidamente **"Continuar con Google"** o pulsa otro método de acceso mientras está en curso, solo se ejecuta una solicitud activa (*single-flight*).
- **Aislamiento estricto entre desarrollo y producción**: Las credenciales de acceso federado, clientes autorizados, usuarios creados y esquemas de datos entre entorno de desarrollo y producción deben permanecer completamente separados sin cruzar sesiones.
- **Pantallas móviles compactas y accesibilidad**: El botón **"Continuar con Google"** y sus mensajes asociados deben garantizar un área táctil mínima de `44×44` dp, contraste adecuado y ausencia total de desbordamientos o recortes en pantallas compactas (`320×640`) con escalado de texto del `130%`.
- **Privacidad y seguridad de credenciales**: Ningún token federado, identificador de aserción ni secreto de cliente debe aparecer en mensajes de error visibles ni en registros de consola del dispositivo.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: La pantalla principal de autenticación DEBE ofrecer una acción visible, accesible y localizada en español bajo la etiqueta **"Continuar con Google"**, alineada con la identidad visual de la plataforma y las guías visuales de acceso con Google, manteniendo convivencia clara con el ingreso por correo/contraseña y el acceso como Aficionado invitado.
- **FR-002**: El botón y flujo de **"Continuar con Google"** DEBEN garantizar un área táctil mínima de `44×44` dp, legibilidad completa sin desbordamientos en pantallas compactas (`320×640`) hasta `130%` de escala tipográfica, y etiquetas semánticas claras en español.
- **FR-003**: El controlador de autenticación DEBE aplicar bloqueo *single-flight* durante todo el proceso de inicio de sesión con Google, impidiendo envíos duplicados o ejecución concurrente con otros botones de acceso mientras exista una solicitud activa.
- **FR-004**: El sistema DEBE verificar conectividad activa a internet antes de iniciar la autenticación federada con Google; si no hay conexión, DEBE cancelar de inmediato mostrando un mensaje claro en español y sin incrementar el contador de intentos fallidos de bloqueo temporal.
- **FR-005**: Al completarse la selección de una cuenta de Google, el sistema DEBE autenticar la identidad federada y validarla contra el servicio central de cuentas de ViFutbol para emitir una sesión unificada y autorizada en el entorno activo (desarrollo o producción).
- **FR-006**: Cuando el correo autenticado por Google corresponde a un usuario nuevo en el entorno activo, el sistema DEBE crear automáticamente su perfil inicial en ViFutbol precargando el correo verificado, nombre completo (con respaldo seguro si viene vacío) y adoptando automáticamente la foto de perfil entregada por Google como avatar inicial editable luego por el usuario (sin sobrescribir posteriormente un avatar personalizado existente, y con respaldo por defecto si Google no entrega foto), manteniendo pendiente la selección de rol y dirigiendo al usuario al flujo de selección de rol deportivo.
- **FR-007**: Cuando el usuario ya posee una cuenta y completó previamente la selección de rol deportivo, el sistema DEBE hidratar su perfil completo (nombre, rol activo, roles autorizados y datos asociados) y dirigirlo directamente a la vista principal de la aplicación.
- **FR-008**: Si una cuenta de Google utiliza un correo electrónico ya existente dentro del entorno activo (registrado previamente con contraseña, confirmado o aún pendiente de verificación), el sistema DEBE vincular o reutilizar automáticamente esa identidad sin crear cuentas duplicadas ni perder su rol activo ni su historial deportivo, marcando el correo como verificado cuando corresponda.
- **FR-009**: Si el usuario cancela manualmente el selector de cuentas de Google, el sistema DEBE interpretar la acción como cancelación voluntaria, restaurar el estado inactivo de los botones, conservar eventuales borradores de correo/nombre que el usuario hubiera escrito y no mostrar alertas de error críticas.
- **FR-010**: Ante fallos de red intermitentes, tiempos de espera agotados, credenciales rechazadas por el servidor o errores inesperados, el sistema DEBE devolver mensajes sanitizados y comprensibles en español, restaurar el estado interactivo y permitir reintentar sin quedar atrapado en carga indefinida.
- **FR-011**: Al ejecutar el cierre de sesión o la eliminación permanente de la cuenta, el sistema DEBE limpiar de manera coordinada la sesión local en caché, la sesión central de ViFutbol y las sesiones activas en los proveedores federados utilizados, garantizando que el próximo intento con Google solicite nuevamente elegir cuenta.
- **FR-012**: La integración DEBE quedar configurada y activada en vivo en la aplicación móvil y en el servicio central de autenticación durante esta entrega, manteniendo aislamiento estricto entre las configuraciones, clientes autorizados y huellas de firma de desarrollo y producción, y prohibiendo exponer secretos privados, tokens federados o credenciales de servidor en el código fuente público o en registros de diagnóstico. Las pruebas automatizadas DEBEN ejecutarse de forma 100% aislada sin depender de interacciones manuales con el selector ni cuentas externas reales.
- **FR-013**: Todos los textos visibles al usuario, validaciones y mensajes de estado relacionados con el acceso con Google DEBEN mantenerse en español centralizados mediante el sistema oficial de localización de la aplicación.

### Key Entities *(include if feature involves data)*

- **Identidad Federada de Google**: Representa el resultado verificado tras seleccionar una cuenta de Google; incluye correo electrónico verificado, nombre visible opcional, URL de avatar opcional e identificador único del proveedor para emitir la aserción de identidad.
- **Cuenta de Usuario en ViFutbol**: Entidad central de perfil vinculada al identificador único de usuario y al correo electrónico; almacena nombre completo, rol activo, conjunto de roles autorizados, estado de finalización del onboarding, avatar opcional y estado de usuario no invitado.
- **Sesión Unificada y Ciclo de Revocación**: Representación coordinada de la sesión activa entre el almacenamiento local del dispositivo, la sesión central de plataforma y el proveedor federado de Google, permitiendo rehidratación offline segura tras autenticarse y revocación completa al cerrar sesión o eliminar cuenta.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: El 100% de los usuarios nuevos que seleccionan su cuenta de Google con conectividad estable completan el acceso y llegan a la pantalla de selección de rol deportivo en menos de 15 segundos, sin crear perfiles duplicados ni requerir verificación adicional de correo.
- **SC-002**: El 100% de los usuarios recurrentes con rol previamente configurado acceden directamente al panel principal en menos de 10 segundos recuperando su rol activo y sus permisos intactos.
- **SC-003**: El 100% de las cancelaciones voluntarias del selector de cuentas devuelven la pantalla a estado interactivo normal en menos de 1 segundo con 0 mensajes de error crítico mostrados.
- **SC-004**: El 100% de los intentos iniciados sin conexión a internet muestran el aviso en español correspondiente en menos de 2 segundos, sin bloqueos de UI ni incremento del contador de intentos fallidos.
- **SC-005**: El 100% de los cierres de sesión y eliminaciones de cuenta revocan la sesión en plataforma central, almacenamiento local y proveedor federado, verificándose que el siguiente ingreso vuelva a mostrar el selector de cuentas de Google.
- **SC-006**: 0 desbordamientos visuales en dispositivos compactos (`320×640`) con escala tipográfica de `130%` y 0 exposiciones de tokens o credenciales en registros de ejecución o archivos rastreados del repositorio.

## Assumptions

- Para realizar el inicio de sesión o registro inicial con Google se requiere conectividad a internet y al menos una cuenta de Google disponible o agregable en el dispositivo; una vez iniciada la sesión, la rehidratación offline en aperturas posteriores continúa operando con la sesión local almacenada.
- Las cuentas autenticadas mediante Google ya cuentan con verificación de propiedad del correo electrónico por parte del proveedor, por lo que no requieren pasar por el flujo pendiente de verificación de correo por código/enlace introducido para registros manuales.
- Las credenciales del proyecto de autenticación federada y clientes de Google se habilitarán en vivo en el entorno de servidor y clientes móviles durante esta entrega, manteniendo pruebas automatizadas aisladas sin cuentas reales.
- Los usuarios nuevos autenticados con Google reciben nombre completo, correo verificado y su foto de perfil de Google como avatar inicial editable luego en su perfil (con respaldo por defecto cuando Google no entregue imagen).
- El acceso como Aficionado invitado y la autenticación por correo electrónico y contraseña continúan operativos sin degradación ni cambios en sus reglas existentes.
