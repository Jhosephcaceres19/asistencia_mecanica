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
- Chat por solicitud con Postgres Changes.
- Mapa de solicitud, permisos GPS, publicación frecuente por Broadcast privado y persistencia de la última ubicación.

## Seguridad y servicios del proyecto

La app no contiene `service_role` ni clave secreta. RLS continúa siendo la autoridad. Las solicitudes pendientes se consultan con columnas limitadas; el detalle no lee ubicación exacta hasta que la solicitud deja de estar pendiente y el usuario es participante.

El mapa usa calles y caminos de OpenStreetMap con marcadores para el punto de asistencia y la ubicación del mecánico; incluye atribución visible. No es Google Maps y aún no calcula rutas, tráfico ni ETA. El seguimiento puede continuar con la app en segundo plano si el sistema concede permiso "Todo el tiempo": Android muestra una notificación persistente de ubicación y iOS habilita el modo de ubicación. El usuario debe iniciar el seguimiento desde un servicio activo. El sistema operativo puede detenerlo si se fuerza el cierre de la app o se restringe su actividad/batería.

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

## Estructura

- `app/`: tema, inicio y navegación.
- `core/`: configuración compartida.
- `features/`: autenticación, perfil, mecánicos, especialidades, solicitudes, chat y seguimiento, cada uno con presentación y acceso a datos.
- `shared/`: cliente Supabase para inyección con Riverpod.
