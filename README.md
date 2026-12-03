# Asistencia Mecánica

Aplicación Flutter organizada por funcionalidades, con Supabase como backend y acceso con Google OAuth.

## Configuración local

Ejecuta Android con la URL del proyecto y la publishable key proporcionada al equipo:

```sh
flutter run --dart-define-from-file=.env.local.json
```

La clave se entrega en tiempo de compilación y no se guarda en Git. Configura en Supabase Auth el proveedor Google y añade `io.supabase.asistencia://login-callback` a las URL de redirección permitidas. Android/iOS tienen registrado el esquema de retorno.

## Funciones disponibles

- OAuth de Google, restauración de sesión, cierre de sesión y rutas de acceso.
- Perfiles de cliente y mecánico; edición del perfil profesional y especialidades.
- Directorio de mecánicos, solicitudes de asistencia, detalle, cancelación, aceptación y transiciones de estado mediante las RPC existentes.
- Chat por solicitud con Postgres Changes y bandeja flotante de conversaciones con avatares y contador de mensajes entrantes mientras la app está abierta. Las notificaciones del sistema cuando la app está en segundo plano/cerrada requieren configurar Firebase Cloud Messaging y APNs.
- Mapa de solicitud, permisos GPS, publicación frecuente por Broadcast privado y persistencia de la última ubicación.

## Seguridad y servicios del proyecto

La app no contiene `service_role` ni clave secreta. RLS continúa siendo la autoridad. Las solicitudes pendientes se consultan con columnas limitadas; el detalle no lee ubicación exacta hasta que la solicitud deja de estar pendiente y el usuario es participante.

### Fotos de perfil de Google

El inicio de sesión solicita los permisos OAuth `email profile` y sincroniza `picture`/`avatar_url` de Google con `public.profiles.avatar_url` cuando ese campo está vacío. Ejecuta una vez en Supabase SQL Editor para permitir que cada usuario actualice su propia foto; conserva la política `profiles_update_own` que limita la fila a `auth.uid()`:

```sql
grant update (avatar_url, updated_at) on table public.profiles to authenticated;
```

Las cuentas existentes sincronizan su foto al abrir la app después de instalar esta versión. La app guarda la URL de Google, no carga una copia al Storage de Supabase.

El mapa usa calles y caminos de OpenStreetMap y muestra una ruta por calles entre la posición del mecánico y el punto de asistencia, junto con distancia y tiempo estimado. Al entrar en el mapa de un servicio `EN_ROUTE` o `IN_PROGRESS`, el teléfono del mecánico inicia el envío de ubicación; el cliente recibe los puntos por Supabase Realtime y ve moverse el marcador. Para volver a abrirlo, usa `Volver al mapa del recorrido` en Inicio o en el detalle mientras esté `EN_ROUTE`; cuando esté `IN_PROGRESS`, usa `Abrir mapa del servicio`. `Confirmar llegada` cambia el estado a `IN_PROGRESS`, pero no cierra el seguimiento. Para compartir la ubicación con la pantalla apagada, el sistema debe conceder permiso "Todo el tiempo": Android muestra una notificación persistente e iOS habilita el modo de ubicación. El sistema operativo puede detenerlo si se fuerza el cierre de la app o se restringe su actividad/batería.

La geometría y el ETA de ruta se solicitan al servicio OSRM configurable con `ROUTING_BASE_URL` (por defecto, `https://router.project-osrm.org`). El servidor demo público sirve para desarrollo y pruebas con uso razonable; antes de producción configura un servidor OSRM propio o un proveedor con SLA. El servicio recibe las coordenadas de inicio y destino para calcular cada ruta. La ruta se vuelve a calcular al avanzar aproximadamente 150 m o tras 45 s.

La base debe tener habilitados los canales privados de Realtime y políticas `realtime.messages` que autoricen al mecánico asignado a publicar y a los participantes a recibir en `service:<request-id>:location`. La aplicación no cambia políticas ni crea tablas. El seguimiento usa Supabase Realtime Broadcast para las posiciones en vivo y guarda la última posición en `mechanic_locations` periódicamente; confirma que las políticas RLS permitan al mecánico actualizar su fila y al participante leer la ubicación del servicio. En Android, permite ubicación "Todo el tiempo" en Ajustes de la aplicación; en iPhone, habilita ubicación "Siempre" cuando el sistema lo solicite.

### Registro de mecánicos desde la aplicación

Después de iniciar sesión con Google, la persona elige si usará la app como cliente o como mecánico. Si la fila `profiles` no existe, la app la crea con el nombre y avatar de Google. Al escoger mecánico, completa años de experiencia, taller, descripción y especialidades. La app actualiza `profiles.role`, crea/actualiza `mechanic_profiles` sin exigir una fila de respuesta de PostgREST y guarda las especialidades seleccionadas. Ejecuta este SQL en Supabase para permitirlo:

```sql
grant update (role, updated_at) on table public.profiles to authenticated;
grant insert on table public.profiles to authenticated;
grant select, insert, update on table public.mechanic_profiles to authenticated;
grant select, insert, update, delete on table public.mechanic_specialties to authenticated;
grant select on table public.specialties to authenticated;

drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own
  on public.profiles for insert to authenticated
  with check (id = (select auth.uid()));

drop policy if exists mechanic_profiles_insert_own on public.mechanic_profiles;
create policy mechanic_profiles_insert_own
  on public.mechanic_profiles for insert to authenticated
  with check (id = (select auth.uid()));

drop policy if exists mechanic_profiles_select_own on public.mechanic_profiles;
drop policy if exists mechanic_profiles_select_authenticated on public.mechanic_profiles;
create policy mechanic_profiles_select_authenticated
  on public.mechanic_profiles for select to authenticated
  using (true);

drop policy if exists mechanic_profiles_update_own on public.mechanic_profiles;
create policy mechanic_profiles_update_own
  on public.mechanic_profiles for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

drop policy if exists mechanic_specialties_select_authenticated on public.mechanic_specialties;
create policy mechanic_specialties_select_authenticated
  on public.mechanic_specialties for select to authenticated
  using (true);

drop policy if exists mechanic_specialties_insert_own on public.mechanic_specialties;
create policy mechanic_specialties_insert_own
  on public.mechanic_specialties for insert to authenticated
  with check (mechanic_id = (select auth.uid()));

drop policy if exists mechanic_specialties_update_own on public.mechanic_specialties;
create policy mechanic_specialties_update_own
  on public.mechanic_specialties for update to authenticated
  using (mechanic_id = (select auth.uid()))
  with check (mechanic_id = (select auth.uid()));

drop policy if exists mechanic_specialties_delete_own on public.mechanic_specialties;
create policy mechanic_specialties_delete_own
  on public.mechanic_specialties for delete to authenticated
  using (mechanic_id = (select auth.uid()));

drop policy if exists specialties_select_authenticated on public.specialties;
create policy specialties_select_authenticated
  on public.specialties for select to authenticated
  using (true);
```

La política existente `profiles_update_own` debe seguir limitando la actualización a `id = auth.uid()` y su `WITH CHECK` también debe verificar ese mismo criterio. `mechanic_profiles` y `mechanic_specialties` contienen los datos profesionales visibles en el directorio; sus políticas de lectura permiten que clientes autenticados vean talleres y especialidades. Estos permisos permiten que cualquier usuario autenticado se auto-registre como mecánico; si el producto requiere aprobación, esa promoción debe moverse a una función/flujo administrativo seguro. Un perfil mecánico puede alternar a modo cliente y regresar sin perder su registro profesional.

### Permitir solicitudes de asistencia

Para que un cliente cree solicitudes solo a su nombre, ejecuta:

```sql
grant insert on table public.service_requests to authenticated;

drop policy if exists service_requests_insert_client_own on public.service_requests;
create policy service_requests_insert_client_own
  on public.service_requests for insert to authenticated
  with check (
    client_id = (select auth.uid())
    and mechanic_id is null
    and status = 'PENDING'
  );
```

La app envía `client_id` igual al usuario autenticado; el mecánico queda sin asignar y el estado usa el valor inicial `PENDING`. RLS impide que una cuenta cree una solicitud a nombre de otra persona o que se asigne a sí misma al crearla.

## Estructura

- `app/`: tema, inicio y navegación.
- `core/`: configuración compartida.
- `features/`: autenticación, perfil, mecánicos, especialidades, solicitudes, chat y seguimiento, cada uno con presentación y acceso a datos.
- `shared/`: cliente Supabase para inyección con Riverpod.
