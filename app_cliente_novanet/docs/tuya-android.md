# Integración de Tuya en Novanet

Se usa Smart Life App SDK **7.11.0**, la versión de `Android_SDK.zip`,
y `security-algorithm-1.0.0-beta.aar` de ese mismo paquete.
Se añade Smart Camera/IPC SDK **7.11.1** desde Maven oficial. Su puente
MediaPipe necesita `thingsmart-framework:7.9.6.2` (versión declarada por
el basekit 7.11.1); sin él, la creación de P2P falla por la clase
`com.thingclips.smart.api.service.MicroService` ausente y devuelve -1360.
Los recursos `assets` y `res` del ZIP corresponden a paneles BizBundle;
la interfaz Flutter propia no los utiliza.

## Configuración local

1. El componente de seguridad debe estar en
   `android/app/libs/security-algorithm-1.0.0-beta.aar`.
   Ya se copió desde el ZIP. Está excluido de Git; otras máquinas y CI
   deben obtenerlo del paquete de esta misma aplicación Tuya.
2. Copiar `android/tuya.properties.example` a `android/tuya.properties`
   si todavía no existe. Completar `appKey` y `appSecret` desde
   **Novanet > Get Key > Android** en Tuya Developer. El archivo local
   está excluido de Git. No son las claves de un proyecto Tuya Cloud.
   Las claves se incorporan al APK como requiere el SDK móvil;
   excluirlas de Git no las convierte en secretos de servidor.
3. Confirmar en Tuya el paquete `com.prestaditonovanet.novanet`.
4. Desde `android`, ejecutar `./gradlew.bat :app:signingReport` y registrar
   en Tuya la huella SHA-256 de la firma `debug`. Para distribución,
   registrar también la firma real de release o de Google Play App Signing.
5. Recompilar por completo después de cambiar las claves; hot reload
   no actualiza la configuración nativa.

## Puente Flutter

`lib/service/tuya_service.dart` expone estado, inicialización, usuario actual,
registro por correo, envío de códigos, inicio de sesión, recuperación de
contraseña y cierre de sesión mediante el canal `novanet/tuya`.
El contexto nativo del SDK se inicializa desde `Application.onCreate`, antes
de crear la primera Activity, como requiere el ciclo de vida del SDK.
`LauncherApplicationAgent.onCreate(application)` se ejecuta también antes
de inicializar Home SDK. El framework usa ese contexto en `MicroContext` al
registrar las llamadas; inicializar solo `ThingHomeSdk` dejaba ese contexto
vacío y Videollamar mostraba `Must call onCreate(application) first`.
`initialize()` es idempotente y comprueba esa configuración desde Flutter.
Las acciones de cuenta y el envío de correos siguen siendo explícitos dentro
del módulo y requieren la autorización mostrada en su pantalla.

```dart
await TuyaService.initialize();
final status = await TuyaService.getStatus();
```

`configured` solo indica que las dos claves locales no están vacías.
`initialized` indica que se ejecutó la inicialización nativa sin excepción.
Ninguno confirma que Tuya Cloud haya aceptado las claves o la firma.
Sin claves, `initialize()` devuelve `TUYA_NOT_CONFIGURED`.
El puente está implementado únicamente para Android.

## Acceso separado al hogar inteligente

El usuario eligió una cuenta independiente de la cuenta Novanet.
La pantalla `lib/screens/tuya_auth_screen.dart` se abre desde la tarjeta
**Hogar inteligente** de la página de inicio, después de los servicios.
La ruta `/hogar-inteligente` se utiliza únicamente para navegación interna.
El arranque siempre utiliza la bienvenida habitual de Novanet, incluso si
Android conserva una ruta inicial de una ejecución anterior.
El módulo utiliza ColorNotifire, las fuentes Gilroy y los fondos existentes
de Novanet, respetando el modo claro u oscuro.
El país predeterminado es Honduras (504), editable antes del registro.
Se debe usar el mismo país al volver a iniciar sesión.

El registro solicita un código por correo solamente al pulsar **Enviar código
al correo**, con propósito 1. Recuperación utiliza propósito 3. El reenvío se
bloquea durante 60 segundos; Tuya también aplica sus propios límites.
La contraseña y los códigos no se guardan en SharedPreferences. El SDK
administra su sesión; Flutter recibe solamente UID, correo y nombre.
SharedPreferences conserva únicamente país y autorización de conexión.
Los logs del SDK están deshabilitados también en debug.

No se crean cuentas ni se envían correos durante la compilación o los tests
de widgets, que utilizan un canal simulado.

## Administración de dispositivos

### Enlace con el proyecto Tuya Cloud

El emparejamiento de la app y el enlace del proyecto Cloud son dos pasos
distintos. El SDK ya registra el dispositivo en el hogar de la cuenta de
Novanet. En Tuya Developer, **Cloud > Novanet > Devices > Link My App**,
la app `com.prestaditonovanet.novanet` está asociada en **Western Europe**
con **Custom Link**, limitado a la cámara seleccionada.
No se necesita incorporar claves Cloud ni permisos de administrador al APK.

El centro de datos del proyecto debe coincidir con el de la sesión real de
la app. El 7 de diciembre de 2026 la consulta de solo lectura del teléfono
confirmó un hogar, un dispositivo propio y región **WE (Western Europe)**.
El proyecto Cloud estaba configurado únicamente para **Eastern America**,
cuya lista mostraba cero dispositivos. El país predeterminado del formulario
no basta para determinar dónde está una cuenta ya registrada: hay que
comprobar `User.domain.regionCode` del SDK.

La edición de prueba limita la cuenta a un centro de datos. Para sustituirlo,
Tuya puede exigir retirar y guardar la región anterior antes de habilitar la
nueva. No se debe restablecer, eliminar ni volver a emparejar la cámara para
solucionar esta diferencia de regiones. Confirmar el resultado en **All
Devices** y revisar el recuento en **Link My App**. Con **Custom Link**, otros
equipos agregados posteriormente requieren selección en **Manage Devices**.
La suspensión del centro anterior requiere un código enviado al correo de
la cuenta Developer. Tuya advierte que suspende OpenAPI/Pulsar en esa región,
conserva los datos del proyecto y permite reactivar el centro posteriormente.

El cambio a **Western Europe** se completó con autorización del usuario y
verificación por correo. La plataforma confirmó **1 app y 1 dispositivo
enlazados**. En **All Devices**, la cámara aparece como **Smart Camera**,
origen **Novanet**, estado **Online**, permiso **Read**. No se modificó ese
permiso ni se congeló el dispositivo. El permiso de lectura no confirma que
el proyecto pueda ejecutar operaciones administrativas como congelamiento.

Diagnóstico explícito con el teléfono conectado y la sesión de Hogar
inteligente abierta:

```powershell
./gradlew.bat :app:assembleDebugAndroidTest
adb install -r ../build/app/outputs/apk/androidTest/debug/app-debug-androidTest.apk
adb shell am instrument -w -r -e class com.prestaditonovanet.novanet.TuyaCloudLinkTest -e cloudLink true com.prestaditonovanet.novanet.test/androidx.test.runner.AndroidJUnitRunner
```

`TuyaCloudLinkTest` solo consulta región, hogares e identificadores de
dispositivos propios/compartidos. No inicia video, micrófono, emparejamiento
ni cambios de configuración; no imprime credenciales de sesión. Se omite
si no se especifica `cloudLink=true`. La comprobación en el teléfono pasó.

Referencia: [Link Devices](https://developer.tuya.com/en/docs/iot/link-devices?id=Ka471nu1sfmkl).

Después del acceso aparece **Mis dispositivos**. Permite crear y seleccionar
hogares, actualizar su lista de equipos (propios y compartidos), buscar por
nombre, consultar estado en línea y abrir las funciones publicadas por cada
modelo. No se importan automáticamente los dispositivos de Nexxt Home,
Smart Life ni de otra cuenta independiente.

`TuyaDeviceBridge` conserva instancias de dispositivo y registra listeners
para cambios de estado, funciones, nombre y desvinculación. Los eventos se
envían por `novanet/tuya_devices`; se liberan al cerrar la Activity o sesión.
No se destruye el SDK global al recrear una Activity.

Los controles utilizan los identificadores y el esquema del equipo, sin
suponer que el interruptor sea el punto 1. Se admiten booleanos, opciones de
lista y números con límites, paso, escala y unidad. Las funciones de solo
lectura y los tipos que requieren un panel específico se muestran sin edición.
Android vuelve a validar permisos de escritura, tipos y límites antes del
envío. La desvinculación requiere confirmación en la pantalla.

### Agregar equipos

1. Crear o seleccionar un hogar y pulsar **Agregar dispositivo**.
2. Elegir Wi-Fi AP, Wi-Fi EZ o cámara por QR.
3. Introducir el SSID y contraseña de la red de 2.4 GHz y confirmar el modo
   de emparejamiento del equipo según su manual.
4. Preparar la conexión con internet disponible (token del hogar).
5. En AP, conectar manualmente el teléfono al punto de acceso del equipo
   desde ajustes y regresar. En EZ o cámara, conservar la conexión al router.
6. Pulsar **Buscar y agregar**. En cámara, mostrarle el QR a la lente.

La búsqueda tiene un límite de 120 segundos en el SDK y un límite de respaldo
de 130 segundos en el puente. El usuario puede cancelarla y se liberan todos
los recursos al salir. Los callbacks de búsquedas antiguas no completan
búsquedas posteriores. Las contraseñas Wi-Fi y los QR solo viven en memoria;
no se guardan ni se escriben en logs. Para Wi-Fi AP/EZ se solicitan permisos
de ubicación y, desde Android 13, dispositivos Wi-Fi cercanos. La cámara con
SSID escrito manualmente no solicita esos permisos adicionales.

Bluetooth y subdispositivos Zigbee no están implementados en este flujo.
Zigbee requiere un concentrador y un flujo propio.

### Video y control de cámaras

Al abrir una cámara se muestra `TuyaCameraPlayer`, con video nativo mediante
`TuyaCameraView` y un canal por vista `novanet/tuya_camera_<id>`.
**Ver en vivo** inicia P2P explícitamente en SD; se puede elegir HD, detener
el video, activar sonido y hablar. El micrófono requiere permiso al pulsar
Hablar. No se implementan capturas, grabaciones ni reproducción de historial.
El botón **Videollamar** aparece tras confirmar compatibilidad mediante
`fetchSupportVideoCall`; la NHC-IP20 vinculada respondió `true` en una
consulta real. Requiere video en vivo y permisos de cámara y micrófono al
pulsarlo. Inicia una llamada saliente `screen_ipc` y espera la aceptación
remota antes de capturar y transmitir video y audio del teléfono.
Incluye vista local superpuesta, **Cambiar cámara** y **Colgar**.
Durante una llamada conectada permite **Silenciar micrófono / Activar
micrófono** y **Apagar mi cámara / Encender mi cámara** de forma independiente.
Apagar la cámara detiene inmediatamente la captura del teléfono y pausa
el canal de video; reactivarla reanuda ese canal sin colgar. El audio de
escucha también puede silenciarse. Las respuestas de operaciones de una
llamada terminada no actualizan los controles de una llamada posterior.

**Pantalla completa** amplía el video en horizontal con controles superpuestos.
Conserva la misma vista de plataforma mediante GlobalKey al pasarla a un
OverlayEntry, sin crear otra conexión. Cerrar la ampliación o pulsar Atrás
restaura la vista y orientación vertical; la llamada continúa. Ir al fondo
o salir del reproductor conserva la política de detener toda transmisión.
Cerrar el visor, salir de sesión o pasar al fondo detiene la captura,
cierra el canal de video/audio y termina la señalización de la llamada.
Los permisos concedidos después de salir no pueden iniciar una llamada.
No se implementan llamadas entrantes ni notificaciones en segundo plano.
La llamada completa con imagen visible en la pantalla del dispositivo
requiere una prueba manual con aceptación en ese extremo; la consulta de
compatibilidad por sí sola no confirma la transmisión.
El dispositivo debe pertenecer a la cuenta autenticada y estar en línea.
Firmware P2P v1 no es compatible con este SDK y recibe un aviso específico.

El estado de reproducción se confirma con el primer frame recibido, no solo
con el callback de conexión. Hay un límite de conexión de 35 segundos y de
audio de 12 segundos. Los siguientes métodos del SDK se encolan fuera de
sus callbacks. Se descartan respuestas antiguas por generación y petición.
Salir, cerrar sesión o enviar la app al fondo detiene video y audio y libera
P2P; regresar no activa automáticamente el micrófono ni el video.

Las flechas PTZ aparecen únicamente si el equipo publica `ptz_control` y
`ptz_stop` escribibles y las direcciones correspondientes. Android valida
el esquema y aplica pulsos de 450 ms con parada al salir o ir al fondo.
Los puntos PTZ no se exponen además como opciones genéricas de edición.
La pantalla principal prioriza video, escuchar, hablar y flechas grandes.
El panel de cámara usa encabezado con estado, vista de video redondeada,
acción principal de videollamada y tarjetas con iconos para los controles.
El botón de colgar se distingue en rojo y los controles activos usan el
acento naranja de Novanet. El movimiento está en una tarjeta propia.
Calidad Normal/HD y detener video se muestran fuera de la llamada; los
ajustes y la administración están en secciones desplegables.
La revisión visual se hizo con datos simulados, fuentes Gilroy y vistas
de teléfono de 412 × 915, sin capturar video privado. Las 16 pruebas de
reproductor y dispositivos pasaron y el análisis estático no reportó incidencias.
Los ajustes secundarios están plegados en **Ajustes de la cámara**; solo
se muestran funciones de cámara con traducción conocida. Los nombres del
esquema del fabricante y los campos internos no se presentan en ese panel.
Visión nocturna, sensibilidad y modo de grabación muestran opciones en
español y conservan los valores originales al enviar comandos.
El esquema se consulta en `ThingHomeSdk.getDataInstance().getSchema(devId)`
con respaldo en `DeviceBean.schemaMap`: el bean del listado de hogares de la
NHC-IP20 no traía ese mapa, aunque la caché del SDK sí contenía los puntos
119 (`ptz_control`) y 116 (`ptz_stop`). Consultar solo el bean ocultaba las
flechas y habría rechazado los comandos. La resolución compartida se usa
al mostrar funciones y al validar sus comandos.

Modelo indicado por el usuario: **Nexxt NHC-IP20**. El manual confirma Wi-Fi
de 2.4 GHz y alta mediante QR, y advierte de restricciones de vinculación con
otra cuenta. La compatibilidad final con la app SDK debe probarse con el equipo.
Manual: https://nexxt-connectivity-frontend.s3.amazonaws.com/media/docs/NHC-IP20_MANUAL.pdf

Pruebas de interfaz y reglas: `flutter test --no-pub
test/tuya_auth_screen_test.dart test/tuya_devices_test.dart
test/tuya_camera_player_test.dart` (15 pruebas).
No vinculan, desvinculan ni cambian equipos reales.

## Validación de arranque

El cierre observado al pulsar **Enviar código** se debía a que Optimus
accedía al almacenamiento del usuario en `onActivityCreated` antes de la
inicialización diferida del SDK. Esto causaba `ExceptionInInitializerError`
por contexto nulo y después `NoClassDefFoundError` en un hilo del SDK.
`TuyaStartupTest` verifica en un dispositivo el SDK real al crear y recrear
la Activity, sin crear cuentas ni enviar correos.
Comprueba además que `MicroContext.getApplication()` sea la aplicación real
y registra/desregistra el módulo de llamadas sin llamar ni activar captura.
Esta prueba ampliada pasó en el Samsung conectado el 27 de noviembre de
2026 (1 prueba, 0 fallos), después de instalar el APK corregido conservando
los datos. Verifica el error de contexto; la aceptación y transmisión de una
videollamada completa siguen requiriendo la comprobación en ambos extremos.
Las pruebas conectadas conservan las instalaciones al terminar mediante
`android.injected.androidTest.leaveApksInstalledAfterRun=true` para impedir
que el ejecutor desinstale la app de desarrollo y sus datos locales.

Verificado el 27 de noviembre de 2026:

- `dart analyze lib/service/tuya_service.dart`: sin incidencias.
- `./gradlew.bat :app:compileDebugKotlin`: finalizó correctamente, incluyendo
  la compilación Flutter y la integración Kotlin con Tuya.
- `./gradlew.bat :app:assembleDebug`: APK de desarrollo generado correctamente.
- `./gradlew.bat :app:connectedDebugAndroidTest`: `TuyaStartupTest` pasó en
  Samsung SM-A055M / Android 15 (1 prueba, 0 errores y 0 fallos).
- `flutter test --no-pub test/tuya_auth_screen_test.dart`: cinco pruebas
  aprobadas (arranque normal de Novanet y navegación interna al módulo, autorización antes de acciones de cuenta, códigos de registro y
  recuperación, bloqueo del reenvío y acceso/cierre sin persistir contraseñas).
- El AAR copiado coincide por SHA-256 con el extraído del ZIP.

El usuario confirmó que su NHC-IP20 ya figura en Mis dispositivos. Las
pruebas de registro y recuperación por correo y la distribución release
requieren validación adicional.

Compilar con `flutter build apk --debug` y probar en un teléfono ARM.
El SDK se configura para ARM de 32 y 64 bits, con Android mínimo API 23.
La app conserva su target API 36; la guía Tuya consultada documenta
target API 35, por lo que es necesario validar el comportamiento en API 36.
Verificar también una compilación release con minificación antes de publicar.

Pendiente de prueba física: emparejamiento y comandos de cada modelo real.
Pendiente de implementación: grabaciones, BLE, Zigbee, escenas y horarios.
No llamar a `ThingHomeSdk.onDestroy()` al destruir una Activity Flutter:
el SDK pertenece al proceso y la Activity puede recrearse.

Guía oficial consultada:
https://developer.tuya.com/en/docs/app-development/integrated?id=Ka69nt96cw0uj

Guías IPC:
https://developer.tuya.com/en/docs/app-development/preparation?id=Ka8j28bt6i7eo
https://developer.tuya.com/en/docs/app-development/livestream?id=Ka6nuvynnjk7h
https://developer.tuya.com/en/docs/app-development/ptzcontrol?id=Ka6nxw2ky6knr

`TuyaStartupTest` comprueba también que el núcleo IPC y su vista se cargan.
`TuyaCameraPreviewTest` se omite normalmente: necesita el argumento
`cameraPreview=true`, una sesión iniciada y una cámara identificable en línea.
Abre video SD hasta recibir un frame y libera la vista; no usa micrófono,
PTZ ni grabación. No imprime identificadores ni imágenes.
Con `cameraControls=true` comprueba el detalle real que el puente envía a
Flutter y exige ambos puntos de movimiento. Agregar `cameraMovement=true`
envía además un pulso corto a la derecha y su parada; sin este argumento
no acciona el motor.

Validación de cámara del 27 de noviembre de 2026:

- APK debug y APK de pruebas compilados e instalados conservando los datos.
- Analizador de los archivos Flutter del visor, dispositivos, servicio y
  esquema: sin incidencias. Las 15 pruebas Flutter pasaron.
- `TuyaCameraPreviewTest`, ejecutado explícitamente con `cameraPreview=true`,
  pasó en el Samsung conectado: recibió un frame real de la cámara vinculada
  y liberó el reproductor (1 prueba, 0 fallos).
- Audio, conversación, cambio HD y movimiento PTZ están implementados pero
  no se activaron en esa prueba; falta verificar su comportamiento físico.

Corrección posterior de movimiento en la misma fecha:

- Compilación debug e instalación conservando datos: correctas.
- Pruebas Flutter de cámara y dispositivos: 10 aprobadas.
- Prueba conectada con `cameraControls=true` y `cameraMovement=true`:
  aprobada. El detalle del puente incluye movimiento y parada; Tuya aceptó
  el comando corto a la derecha y se ejecutó la ruta de parada. El test
  no mide la posición física del motor.

Simplificación posterior: 11 pruebas Flutter de cámara y dispositivos
aprobadas, incluyendo nombres de fabricante en chino ocultos, ajustes
plegados y selección de visión nocturna en español con el valor nativo
correcto. Analizador de los tres archivos modificados: sin incidencias.
Opciones de cámara documentadas por Tuya:
https://developer.tuya.com/en/docs/iot/f?id=K9gf47qbzhnj3

Videollamada: 8 pruebas del reproductor aprobadas (permisos, no inicio
automático, colgar y concesión de permisos después de ir al fondo).
Ampliación posterior: 10 pruebas del reproductor aprobadas, incluyendo
micrófono y cámara independientes, controles durante pantalla completa,
rotación simulada y salida con Atrás sin recrear el visor ni colgar.
APK debug compilado e instalado conservando datos; arranque/recreación
y recepción de un frame real del visor pasaron otra vez con esta versión.
Analizador del reproductor y sus pruebas: sin incidencias. La llamada
saliente y su aceptación remota quedan pendientes de comprobación manual.
Guías oficiales:
https://developer.tuya.com/en/docs/app-development/videocall?id=Kdfiptfe3joyp
https://developer.tuya.com/en/docs/app-development/two-way-av-call?id=Ke7sa7e8tqpgi

## Rediseño en Paper mediante MCP

Revisión del 1 de diciembre de 2026: la barra de pantalla completa usa
iconos de 44 px, fondo semitransparente y etiquetas mediante tooltips y
accesibilidad. Cabecera y barra se ocultan después de 4 segundos sin uso;
tocar el video o **Mostrar controles** las recupera. No se ocultan mientras
una operación está en curso o se muestra un error. Se cancela el temporizador
al salir o destruir la vista. Las 11 pruebas del reproductor pasaron,
incluyendo recuperación de controles sin recrear la conexión ni colgar.

Diseño editable de dispositivos, visor, videollamada y pantalla completa:
https://app.paper.design/file/01M8FJ6AEBJJAYC03H068DFA35/p-1-0

Se utilizó el enlace MCP local de Paper y sus herramientas de diseño,
capturas y exportación de JSX/estilos. Tras terminar los bocetos, el usuario
autorizó aplicarlos directamente. Flutter utiliza las medidas exportadas:
24 px de margen de página, tarjetas de 20–24 px de radio, iconos en espacios
fijos de 44–48 px y acción principal de 54 px. Conserva las fuentes Gilroy
de Novanet; el documento Paper usa Inter como referencia disponible.

La lista muestra cantidades reales, búsqueda y filtros por tipo de equipo.
Las tarjetas navegan a los controles existentes; no incluyen interruptores
de encendido inventados. Se mantienen creación/selección de hogares,
emparejamiento y cierre de sesión. El visor usa controles compactos con
etiquetas accesibles, ajustes plegados, calidad en un menú sobre el video
y barra flotante de llamada en horizontal. La vista local se coloca en la
esquina inferior derecha. El esquema claro/oscuro conserva el contraste.

Validación: 22 pruebas de acceso, dispositivos y reproductor aprobadas;
analizador de los tres archivos de interfaz sin incidencias. Se revisaron
capturas de Flutter con datos simulados de 390 × 844 en claro y oscuro,
sin almacenar imágenes de cámaras reales. Los nombres y equipos de los
bocetos son ejemplos; la app consulta exclusivamente la cuenta autenticada.


## Alertas, archivos locales, rutinas, horarios y firmware (2026-12-01)

- **Escenas y automatizaciones**, en el hogar seleccionado: listar, crear
  escenas con varias acciones, ejecutarlas y eliminarlas; automatizaciones
  con una condición de estado de otro dispositivo, activar/desactivar y
  eliminar. Se consultan las funciones de condición/acción admitidas por
  Tuya antes de ofrecerlas. El editor inicial admite interruptores y enums;
  no incorpora condiciones meteorológicas, valores numéricos, geocercas ni
  edición de rutinas existentes. Se evita usar el mismo dispositivo como
  condición y acción, y se excluyen motores, reinicios y formateos.
- **Alertas de seguridad**, dentro de una cámara: activar los detectores de
  movimiento/sonido/personas que publique su esquema y consultar el historial
  por día local, con paginación de 30 eventos y nombres de evento en español.
  Se consultan códigos y horas; no se descargan imágenes cifradas ni videos
  adjuntos. Los sensores conservan sus controles y estados actuales, pero
  este historial específico utiliza el servicio de mensajes IPC.
- **Capturar / Grabar**, en el visor normal y en el menú compacto de pantalla
  completa. El SDK captura/graba la transmisión remota; estas acciones no
  activan la cámara ni el micrófono del teléfono. Estado REC confirmado por
  Android. Archivos con nombres únicos, exportados mediante MediaStore a
  Pictures/Novanet y Movies/Novanet en Android 10+. En Android 6–9 se solicita
  almacenamiento solamente al guardar. La salida, segundo plano y pérdida
  de conexión finalizan la grabación antes de destruir P2P. Si falla exportar
  a la galería se conserva el original privado para evitar eliminarlo.
- **Horarios y temporizadores**, por equipo: crear, editar, activar/desactivar
  y eliminar horarios del grupo `novanet` mediante IThingCommonTimer. Horas
  HH:mm y días en orden domingo–sábado. Las acciones usan IDs/valores reales
  del esquema y no se ejecutan inmediatamente al guardar un horario. Cuenta
  regresiva solo cuando existe un DP countdown numérico, en segundos y sin
  escala, compatible con el equipo; los minutos se validan contra min/max/step.
- **Actualizar firmware**, por equipo: consultar módulos/versiones y usar
  IThingOTAService con prevalidación, confirmación del usuario y eventos de
  progreso. Solo se inicia si el SDK anuncia una versión disponible y
  canUpgrade no es falso. La sesión nativa conserva el seguimiento al cambiar
  de pantalla y vuelve a consultar al abrir. No inicia OTA desde una consulta.

### Notificaciones con la aplicación cerrada: pendiente de configuración

El usuario confirmó que todavía no tiene Firebase. No se incorporó una
configuración ficticia ni se presenta el historial como push activo. Para
completarlo hace falta crear Firebase para `com.prestaditonovanet.novanet`,
configurar FCM en el cliente Android y en Tuya Developer, registrar el token
para la cuenta Tuya y comprobar permisos, recepción y desvinculación al salir.
Las notificaciones existentes de Novanet no se modificaron. Guía oficial:
https://developer.tuya.com/en/docs/app-development/pushfcm?id=Ka6ki8lbkcqbv

### Validación

28 pruebas Flutter aprobadas (acceso, equipos, visor y nuevos flujos),
analizador de seis archivos sin incidencias y APK debug compilado. Se revisaron
cuatro capturas de pantallas nuevas con datos simulados a 390 × 844.

Prueba Android real de solo lectura con la cuenta ya abierta y NHC-IP20:
0 escenas, 7 opciones de acción, 9 opciones de condición, 0 horarios Novanet,
1 módulo de firmware y primera página de 30 alertas en las últimas 24 horas.
No se crearon rutinas ni horarios en la cuenta durante esta comprobación.
La prueba de inicio del SDK y la de finalizar un grabador P2P simulado también
pasaron. No se actualizó firmware, no se efectuaron llamadas ni se almacenó
contenido de una cámara real. Captura y grabación requieren una prueba manual
posterior desde sus botones para verificar los archivos reales en la galería.

Consulta opt-in (no abre video ni cambia el equipo):
`am instrument -w -r -e class com.prestaditonovanet.novanet.TuyaCameraPreviewTest -e cameraPreview true -e cameraFeatures true com.prestaditonovanet.novanet.test/androidx.test.runner.AndroidJUnitRunner`


## Galería de capturas y grabaciones (2026-12-01)

Dentro de una cámara, **Capturas y grabaciones** abre la galería local de
Novanet, con miniaturas, fecha/hora, filtros Todos/Capturas/Videos y paginación
de 60 archivos. Incluye archivos del álbum Novanet de todas las cámaras de
ese teléfono; los nombres anteriores no identifican el dispositivo de origen.
Una captura abre un visor con zoom dentro de la app. Los videos se abren
mediante ACTION_VIEW en el reproductor de Android, con permiso temporal de
lectura para su URI; se informa si no hay reproductor compatible.

TuyaMediaLibrary consulta únicamente Pictures/Novanet y Movies/Novanet,
con el prefijo de archivos generados por la app. En Android 10+ no solicita
acceso general a fotos/videos para los medios que pertenecen a Novanet.
Android 6–9 solicita el permiso de almacenamiento cuando es necesario.
Las imágenes se decodifican fuera del hilo principal con resolución limitada;
los URI de miniaturas/visores deben proceder de una consulta del álbum.
No requiere conectar la cámara para consultar archivos ya guardados.

Pruebas Flutter de filtros, visor, apertura de video y estado vacío aprobadas,
junto con las siete pruebas existentes de dispositivos. La prueba Android de
álbum usa una imagen sintética y la elimina al terminar; no captura contenido
de cámaras reales ni modifica archivos del usuario.


## Fotos de las alertas de movimiento (2026-12-01)

El usuario aclaró que quiere las fotos generadas por la cámara al detectar
movimiento. Se muestran en **Alertas y fotos de la cámara**, dentro del equipo,
con fecha, miniatura, número de imágenes y visor ampliado con zoom y navegación
entre fotos de un mismo evento. Se conserva selección de día y paginación del
historial. Una alerta sin adjunto se identifica como **Sin foto adjunta**.
La galería local anterior queda identificada como **Capturas del teléfono**.

El puente consulta attachPicList/attachPics de CameraMessageBean y conserva
los adjuntos en memoria vinculados al dispositivo/evento autenticado. Flutter
recibe IDs y cantidades; no recibe URLs firmadas ni claves. securityAlertImage
solo acepta eventos previamente consultados de ese dispositivo. La descarga y
el descifrado utilizan IThingIPCTool.downloadEncryptedImg del SDK, separando
path@key según la documentación de Tuya; los eventos sin cifrar usan clave
vacía. Se limita la resolución de miniatura/visor, se comprime fuera del hilo
principal y se devuelve JPEG en memoria. Se descartan los resultados si cambia
la sesión; no se exportan estas fotos al álbum local. Una imagen vencida o no
disponible muestra un mensaje y permite reintentar.

Guía de imágenes cifradas:
https://developer.tuya.com/en/docs/app-development/encryptimage?id=Ka6nxw2hetr2y

Pruebas Flutter de fotos por ID, miniaturas, ampliación, navegación entre
adjuntos y eventos sin imagen aprobadas, junto con los flujos existentes de
seguridad y equipos (13 pruebas en esta ejecución).


En SDK 7.11.1, cuando needPullEncKey está activo, la lista de mensajes resuelve
la clave y la añade a **attachPics**. **attachPicList** puede conservar el URL
original sin la clave. TuyaAlertImages da prioridad al campo ya resuelto y
normaliza/deduplica los adjuntos. Se cubre este caso con metadatos sintéticos
sin exponer claves reales. No hace falta activar Firebase para consultar
estas fotos; Firebase sigue pendiente únicamente para avisos push.


Validación real final aprobada en NHC-IP20: 30 alertas en las últimas 24 horas,
las 30 con foto adjunta; se descargó y descifró correctamente la miniatura de
la primera alerta mediante el puente usado por Flutter, sin guardarla en la
galería ni imprimir imagen, URL o clave. Las dos pruebas Android del resolver
de adjuntos también pasaron. APK corregido instalado conservando sesión.


## Rendimiento y continuidad del visor (2026-12-01)

Se detectó que una página oculta podía conservar el P2P activo mientras el
historial construía/descargaba todas las fotos. La navegación de páginas ahora
pausa el visor mediante RouteObserver<PageRoute>; los menús de calidad y otros
PopupRoute no detienen el video. Al volver se requiere Ver en vivo, evitando
reiniciar micrófono/cámara o una llamada automáticamente.

El historial usa ListView.builder y margen de precarga pequeño; los adjuntos
fuera de la vista no crean descargas ni texturas de inmediato. Las descargas
nativas de fotos se limitan a dos simultáneas y se descartan trabajos vencidos
antes de procesarlos. Las ráfagas de eventos DP se agrupan cada 250 ms y no
inician consultas de detalle concurrentes; los eventos OTA no fuerzan reconstruir
los controles de cámara en cada porcentaje.

TuyaPreviewHealth cuenta frames decodificados sin copiar píxeles ni enviar cada
frame a Flutter. Se utiliza onReceiveVideoFrameData: onReceiveFrameYUVData está
muestreado por el timestamp del SDK y no representa FPS reales. Se revisa la
recepción cada tres segundos. En vista previa simple se indica buffering tras
10 segundos sin cuadros y se permite hasta dos reconexiones tras 20 segundos,
canceladas al detener/salir. No reconecta durante videollamada, micrófono activo,
grabación o cambio de audio; conserva los controles para poder terminar esas
operaciones. El temporizador inicial de conexión sigue siendo independiente.


Las fotos de alerta se expulsan de la caché de imágenes decodificadas cuando
su widget se destruye, liberando texturas al salir de la foto o desplazarla
fuera de la vista. Se comprobó que cerrar el visor devuelve el número de
entradas decodificadas al nivel anterior. La integración conservó los botones
de captura/grabación y el indicador REC, cubiertos por la prueba existente.

Validación: 35 pruebas Flutter aprobadas; después del último ajuste de caché
se repitieron las 7 pruebas de fotos/funciones afectadas, todas aprobadas.
Análisis de los archivos modificados sin incidencias. Prueba Android de la
política de recepción aprobada. Prueba real de vista previa SD sostenida:
303 cuadros decodificados, duración de medición 32.244 s (incluye arranque),
separación máxima entre cuadros de 132 ms y último cuadro recibido 29 ms antes
de consultar. Se verificó avance en cada intervalo de 10 s, sin pausas largas.
No es una comparación de FPS antes/después ni garantiza la red en sesiones
futuras. La consulta y descifrado de foto real de alerta también volvió a pasar.
No se activó micrófono, captura del teléfono, grabación ni movimiento PTZ.


## Corrección de controles en pantalla completa (2026-12-01)

La barra inferior contenía un Center sin heightFactor dentro de un Positioned
con bottom/left/right y sin altura. Podía ocupar la altura disponible y centrar
los controles verticalmente. Ahora el contenedor ajusta su altura al contenido,
queda a 12 px del borde seguro inferior y mide 60 px de alto. Los botones se
presentan en una sola fila, con desplazamiento horizontal si faltara anchura.

Cambiar cámara conserva su espacio, deshabilitado cuando la cámara del
usuario está apagada, para evitar desplazar los demás controles. Los errores
se muestran en un aviso independiente sobre la barra. REC se integra en la
cabecera y no se solapa con el estado de llamada; permanece visible al ocultar
los controles. Se conserva la conexión y el ocultamiento tras cuatro segundos.

Validación: 15 pruebas del visor aprobadas, análisis sin incidencias y captura
simulada horizontal revisada. Se verifican geometría inferior, alineación,
separación entre botones, zonas seguras y posiciones estables al apagar la cámara.
