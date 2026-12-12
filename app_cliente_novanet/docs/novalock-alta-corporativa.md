# Alta corporativa de dispositivos Novanet

Estado al 10 de diciembre de 2026: API publicada en IIS con autorización expresa
para esta publicación. Las comprobaciones HTTPS de Session, Prepare y AccountConfirm
rechazan solicitudes sin autenticar (401 UNAUTHENTICATED). La prueba de activación
de un equipo nuevo está pendiente. El APK actualizado se instaló conservando los
datos y arrancó correctamente, sin errores fatales recientes. La comprobación
en el teléfono actualizado confirmó acceso común y hogar de pruebas vacío.
No se han migrado equipos.

## Flujo implementado

1. El cliente entra a Novanet y a su cuenta personal de Hogar inteligente.
2. Al preparar el alta verifica el correo de Hogar inteligente mediante un código.
   Puede usar un correo distinto al de Novanet. El código se envía únicamente
   al pulsar el botón; vence en cinco minutos, admite cinco intentos y tiene
   límites de envío (tres por hora por cliente o correo, intervalo de 60 segundos).
3. La API valida la sesión de Novanet y la identidad Tuya. Reserva un hogar
   corporativo exclusivo por cliente y añade su cuenta como miembro común,
   sin permisos de administrador o propietario. No comparte hogares de otros clientes.
4. El servidor genera un token temporal para ese hogar bajo el UID corporativo.
   El teléfono recibe el token temporal y utiliza su sesión personal para activar.
   Nunca recibe contraseña, sesión propietaria ni claves Cloud de Novanet.
5. La API comprueba propietario, hogar, resultado de activación del token y
   delegación antes de registrar la asignación y mostrar el alta como exitosa.
   Si falla, no recurre al alta personal.
6. La app impide al destinatario renombrar, desvincular, restablecer o formatear
   el equipo. Conserva las funciones de uso compatibles con su permiso y con
   las restricciones administrativas que ya aplica ORION.

El acceso se delega mediante membresía común de un hogar corporativo aislado,
no mediante entrega de la cuenta técnica ni cambio de sesión en el teléfono.
La verificación del correo vincula ambas identidades sin exigir la misma contraseña.

## Configuración y publicación

La migración idempotente `Novanet_API/Database/NovalockAltaCorporativa.sql`
crea `NovalockClienteHogar`, `NovalockDispositivoAsignado` y
`NovalockCuentaVerificacion`. Ya se ejecutó en la base compartida; las tres
estaban vacías al preparar esta versión.

La API requiere `Novalock:OnboardingEnabled`, `Novalock:Tuya:Endpoint`,
`ClientId`, `ClientSecret` y `AppSchema`. La región verificada es WE y el
esquema es `prestaditonovanetnovanet`. Las claves están solo en el paquete privado
ignorado de publicación, no en el código fuente ni el APK.

Los endpoints Session, AccountChallenge, AccountConfirm, Prepare y Complete
están bajo `/api/Novanet/Novalock`. Usan sesiones/tickets protegidos y caducables,
validación en servidor, límites de peticiones y exclusión de cuerpos de los logs.
La clave de protección de datos debe persistir entre reinicios del servidor;
si se pierde, los clientes deben iniciar nuevamente el flujo.

El orden de activación es publicar y comprobar la API, instalar el APK actualizado,
y luego probar el alta de un equipo autorizado. El usuario autorizó explícitamente omitir la validación del certificado autofirmado
de Web Deploy únicamente para esta publicación. La excepción se aplicó al comando
de publicación; no se cambió la validación TLS de la API ni del teléfono.

## Comprobaciones realizadas

- Token corporativo real: región WE y caducidad de 300 segundos; contenido secreto.
- Cloud: propietario corporativo conservado, cuenta personal de prueba sin permisos
  de administrador ni propietario en el hogar vacío autorizado.
- Teléfono: cuenta personal con rol común 0, invitación aceptada (estado 2), hogar vacío.
- Veinte comprobaciones del servidor sobre identidad, permisos, activación y firma.
- Siete pruebas nativas de propiedad y restricciones.
- Pruebas Flutter del broker, autenticación, alta y pantallas; incluye solicitar
  y confirmar el código sin enviar correos reales durante las pruebas.

El envío real del correo, la activación QR/AP de un equipo nuevo y el video/controles
como miembro común aún requieren validación de extremo a extremo tras publicar.
El proyecto Cloud muestra enlace de dispositivos «Custom Link»; hay que comprobar
la autorización de los equipos nuevos antes de garantizar su aparición automática.
No se ha ampliado silenciosamente a todos los dispositivos de la app.

## Vinculación fuerte

El propietario Cloud y la vinculación fuerte del fabricante son conceptos distintos.
El servidor conserva la propiedad de Novanet durante este flujo. Que un equipo
continúe reclamando esa cuenta tras un restablecimiento depende de la modalidad
fuerte que implemente y tenga configurada su producto. No se bloquea físicamente
el botón RESET. Esa protección debe comprobarse en un equipo autorizado y no
se infiere únicamente de la respuesta de alta.

La renovación de IoT Core observada vence el 10 de junio de 2027 a las 10:10:42,
según la consola; no el 6 de octubre.

## Selector Wi-Fi en el alta

La pantalla permite elegir entre las redes de 2.4 GHz detectadas por Android e
introducir solamente la contraseña. La búsqueda es explícita, requiere ubicación
precisa y ubicación/Wi-Fi activados, y tiene un límite de ocho segundos. Cuando
Android limita los escaneos se muestran resultados recientes con una advertencia.
Se eliminan duplicados por SSID y se distingue la red conectada a 2.4 GHz.
La lista no se envía a la API; no se consultan coordenadas ni se cambia la conexión.
Se mantiene la entrada manual para redes ocultas. Cambiar de red seleccionada
borra la contraseña anterior. Elegir una red no inicia el emparejamiento.

## Diagnóstico de rechazo por IP (10 de diciembre de 2026)

El teléfono mostró TUYA_1114 al preparar la conexión, antes de verificar el correo
ni activar un dispositivo. La consola tiene habilitada la lista de IP autorizadas
en Western Europe con una entrada: 190.6.197.90. El usuario indica que esa es
la salida del servidor. La configuración preparada/publicada coincide con el
Client ID de ese proyecto y el endpoint WE. Una petición firmada de autenticación
desde la computadora sí fue aceptada; no se imprimió ni guardó el token.
El DNS de entrada de api.novanetgroup.com resuelve a 190.92.45.106; eso no demuestra
su IP de salida. Los logs de API de Tuya estaban deshabilitados y no se activaron.

Se preparó una mejora del error 1114 que conserva el código y muestra solamente
la IP que Tuya devuelve, validada con IPAddress.TryParse, sin copiar el mensaje
crudo ni datos de la petición. Pasaron 22 comprobaciones del servidor y la
compilación de publicación. Esta mejora todavía requiere una nueva publicación;
la autorización previa para omitir el certificado estaba limitada a aquella
publicación. No se modificó la lista de IP autorizadas ni ningún dispositivo.

### IP de salida confirmada por Tuya

El diagnóstico se publicó con autorización expresa para esa nueva publicación
(incluida la excepción del certificado solamente para esa publicación). La API
siguió respondiendo 401 UNAUTHENTICATED a la comprobación sin credenciales.
Se repitió únicamente Preparar conexión en el teléfono, sin iniciar búsqueda.
Tuya devolvió como IP rechazada **190.92.45.106**, mostrada por la app con
TUYA_1114. Esta respuesta confirma la salida del servidor para esa solicitud;
190.6.197.90, indicada por el usuario, es la única entrada observada en la lista.
No se cambió la lista de IP autorizadas, no se enviaron códigos y no se agregó
ni restableció ningún equipo durante este diagnóstico. Corregir la lista requiere
autorizar específicamente la adición de 190.92.45.106, conservando la entrada actual.

### Lista de IP corregida y comprobación desde el teléfono

Con autorización expresa del usuario se añadió 190.92.45.106 en Western Europe
sin retirar 190.6.197.90. La consola mostró ambas filas guardadas y luego un total
de dos IP autorizadas, con la protección por IP todavía habilitada.
Se pulsó únicamente Preparar conexión en el teléfono conectado. La consulta Cloud
de la API publicada superó el rechazo 1114 y el flujo mostró la solicitud de
confirmar el correo personal y el botón Enviar código de verificación.
No se pulsó ese botón: no se enviaron correos ni se verificó un código en esta
comprobación. El token de alta y el emparejamiento real siguen pendientes de esa
verificación. No se agregó ni restableció ningún dispositivo.

## Corrección del envío de verificación

El teléfono mostró VERIFICATION_DELIVERY_FAILED. Se consultó de solo lectura
Correo/ListarCorreos con la autenticación que ya utiliza SendEmailHelper, sin
imprimir credenciales de los perfiles. La respuesta confirmó que el perfil
NOVALOCK_VERIFICACION no existe y C002 sí está configurado. Ese campo selecciona
un perfil SMTP, no un nombre libre de evento. Se corrigió NovalockController para
usar C002, el perfil existente que Novanet ya utiliza en otros envíos.
La API compiló y se preparó el paquete api-mail-fix; todavía no se publicó esta
corrección. No se enviaron correos de prueba desde herramientas durante el diagnóstico.
La consulta SQL limitada a la cuenta personal de prueba encontró dos solicitudes
en la última hora, ambas usadas con cero intentos de confirmación (fallo de entrega).
Los límites de envío y la verificación por código se mantienen. El reintento real
se hará solo después de publicar y de autorización explícita para enviar el código.

### Corrección de correo publicada y envío aceptado

El usuario autorizó esta publicación, la excepción del certificado solo para ella
y el envío de un único código a isaacramos191969@gmail.com. La publicación terminó
correctamente y la API siguió rechazando solicitudes no autenticadas con 401.
Se pulsó una sola vez Enviar código de verificación en la app. El servicio devolvió
éxito y apareció el diálogo Confirma el correo de tu hogar con el destinatario
oculto y el campo de seis dígitos. Esto comprueba aceptación por el servicio,
no recepción final en la bandeja del destinatario. No se leyó ni introdujo el
código, no se inició búsqueda y no se agregó ni restableció ningún dispositivo.
El usuario debe introducir el código recibido; vence a los cinco minutos del envío.
