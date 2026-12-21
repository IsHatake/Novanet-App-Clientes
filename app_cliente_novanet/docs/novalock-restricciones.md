# Restricciones administrativas de dispositivos en Novanet

ORION permite suspender manualmente todas las funciones de un dispositivo o
restringir controles, video, audio/videollamadas, nuevas capturas/grabaciones,
escenas/horarios, administración, actualizaciones o consulta de alertas.
No se calcula mora ni se suspenden equipos automáticamente.

## Funcionamiento

- Las políticas se identifican por el ID estable del dispositivo Tuya.
- ORION exige el dispositivo autorizado al proyecto, el permiso
  `Orion_Novalock_Camaras_Administrar`, la habilitación de escritura, CSRF y motivo.
- La política y su historial se escriben en una transacción con versión esperada.
  Dos operadores no pueden sobrescribirse silenciosamente.
- La API tiene exclusivamente una ruta GET para el móvil. Devuelve capacidades
  bloqueadas, versión y duración de autorización; no devuelve deuda, motivo,
  operador, datos de clientes ni credenciales. No existe una ruta pública de escritura.
- Android comprueba la política antes de acciones del puente SDK y del visor
  nativo. Flutter muestra el bloqueo; modificar la interfaz no elimina la
  comprobación del puente nativo de esta versión.
- Una autorización se conserva hasta 15 segundos. El visor revisa las sesiones
  abiertas cada 15 segundos, más hasta 6 segundos de consulta, y cierra video,
  audio/llamadas/grabación según la restricción. Se permite detener, silenciar
  o colgar aunque exista un bloqueo.
- Si la consulta no es válida o no hay conexión cuando expira la autorización,
  no se autorizan nuevas operaciones. Una fila inexistente permite las funciones;
  una base de datos no disponible devuelve 503 y no permite un acceso por defecto.
- Reactivar significa guardar una selección vacía en ORION, con motivo.

## Despliegue y validación

1. En la base compartida por `OrionConnections` y `NovanetConn`, ejecutar el
   script idempotente `Database/Scripts/NovalockPoliticas.sql` de ORION. Solo crea
   dos tablas nuevas; no inserta restricciones ni cambia dispositivos reales.
2. Publicar Novanet_API con `Controllers/DispositivosController.cs`.
3. Comprobar que `GET https://api.novanetgroup.com/api/Novanet/Dispositivos/Politica/{id}`
   devuelve JSON con `blocked`, `version` y `leaseSeconds`, sin datos administrativos.
4. Publicar ORION y distribuir la app Android nueva. No instalar primero la app
   en clientes mientras la API no esté disponible: su comprobación es obligatoria.
5. Con un equipo de prueba y motivo, suspender desde ORION y verificar el rechazo
   de controles, el cierre del visor activo y la reactivación. Verificar también
   pérdida de red y conflictos entre operadores. No hay suspensiones reales aplicadas
   durante las pruebas automatizadas de este cambio.

## Alcance y límites

La aplicación instalada previamente no contiene estas comprobaciones. Es necesario
actualizarla; este cambio no incluye un mecanismo para impedir instalar una APK
anterior o modificada. Tampoco puede impedir físicamente restablecer un equipo,
controlarlo desde otra app, utilizar su red local fuera de Novanet ni recuperar
archivos ya guardados en el teléfono.

Las escenas y temporizadores que ya ejecuta Tuya siguen funcionando en la nube.
Bloquear automatizaciones aquí impide crearlas o ejecutarlas desde esta app,
pero no elimina ni desactiva las existentes. Para una suspensión del propio
hardware o aplicable a todos los clientes SDK se necesita un producto/firmware
que admita bloqueo de servicio administrado por el proveedor.
Una orden que el SDK ya envió no se revierte retroactivamente. En particular,
una actualización de firmware en curso no se interrumpe al cambiar la política.

Los controles existentes de congelamiento Cloud siguen separados: tienen un
alcance diferente y no se presentan como un bloqueo total del hardware.

## Verificaciones

Pruebas de ORION: permisos/CSRF, validación de capacidades, guardado y preparación
de reactivación sin envío automático. Pruebas Flutter: suspensión, recuperación
del acceso y fallo de verificación. Pruebas JVM: capacidades bloqueadas, métodos
de control y operaciones de parada que siempre deben permanecer disponibles.
La API y ORION deben compilar antes de publicar.

## Estado del despliegue (9 de diciembre de 2026)

Las tablas se crearon sin insertar políticas ni entradas de historial. La API se
publicó en el perfil IIS existente y se comprobó por HTTPS público: consulta
200 con selección vacía, identificador inválido 400 y POST 405. La publicación
requirió una excepción del certificado autofirmado del servicio interno de IIS,
autorizada por el usuario exclusivamente para este despliegue; no se modificó
la validación HTTPS de la API ni de la app.

El APK se instaló en el teléfono de prueba autorizado y se verificó la consulta
del detalle de la alarma sin enviar órdenes al equipo. Los demás
clientes deben recibir la versión nueva antes de considerar activa la restricción
en sus teléfonos. No se suspendió ningún equipo real durante este despliegue.
