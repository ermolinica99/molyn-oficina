-- ============================================================
--  MOLYN · Incidencias (soporte técnico dentro de la aplicación) · BASE REAL
--  Ejecutar completo en el Editor SQL de Supabase. Se puede ejecutar más de una vez.
--
--  OJO con la privacidad: la base real todavía usa la clave pública (anon) para todo, como el resto de
--  tablas. La aplicación enseña a cada persona solo sus incidencias y al administrador todas, pero esa
--  separación la hace la web, no la base de datos. Cuando se pase la seguridad nueva (cuentas de Oficina
--  y contraseña de planta, ver pruebas/sql/03_seguridad.sql) pasan a ser privadas de verdad.
--  Es compatible con las tablas de pruebas (mismas columnas + clave_autor).
-- ============================================================

create table if not exists incidencias (
  id            bigserial primary key,
  creada_at     timestamptz not null default now(),
  auth_uid      uuid default auth.uid(),                   -- solo se usa con la seguridad nueva
  clave_autor   text,                                      -- quién la envió: 'o:email' (Oficina), 'p:id' (puesto) o 'e:id' (encargado)
  origen        text not null check (origen in ('oficina', 'planta')),
  autor         text,
  texto         text not null check (length(trim(texto)) > 0 and length(texto) <= 6000),
  contexto      jsonb not null default '{}'::jsonb,
  captura       text check (captura is null or length(captura) <= 900000),
  estado        text not null default 'nueva' check (estado in ('nueva', 'en_revision', 'resuelta', 'no_posible', 'mas_datos')),
  respuesta     text,
  respondida_at timestamptz,
  actualizada_at timestamptz not null default now()
);
create index if not exists incidencias_estado_idx on incidencias (estado, creada_at desc);
create index if not exists incidencias_clave_idx on incidencias (clave_autor, creada_at desc);

create table if not exists incidencia_mensajes (
  id            bigserial primary key,
  incidencia_id bigint not null references incidencias(id) on delete cascade,
  creado_at     timestamptz not null default now(),
  de            text not null check (de in ('admin', 'usuario')),
  autor         text,
  texto         text not null check (length(trim(texto)) > 0 and length(texto) <= 4000)
);
create index if not exists incidencia_mensajes_idx on incidencia_mensajes (incidencia_id, creado_at);

do $$
declare t text;
begin
  foreach t in array array['incidencias', 'incidencia_mensajes'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "anon_select" on public.%I', t);
    execute format('create policy "anon_select" on public.%I for select to anon using (true)', t);
    execute format('drop policy if exists "anon_insert" on public.%I', t);
    execute format('create policy "anon_insert" on public.%I for insert to anon with check (true)', t);
    execute format('drop policy if exists "anon_update" on public.%I', t);
    execute format('create policy "anon_update" on public.%I for update to anon using (true) with check (true)', t);
    execute format('drop policy if exists "anon_delete" on public.%I', t);
    execute format('create policy "anon_delete" on public.%I for delete to anon using (true)', t);
  end loop;
end $$;
grant select, insert, update, delete on incidencias, incidencia_mensajes to anon;
grant usage, select on sequence incidencias_id_seq, incidencia_mensajes_id_seq to anon;

-- ------------------------------------------------------------
--  Quién gestiona las incidencias (sección «Incidencias» con contador, responder, cambiar estado, borrar):
--  solo los usuarios de Oficina con soporte = true. El resto solo puede enviar y ver las suyas.
--  Sustituye el email por el tuyo (el de tu usuario de Oficina) y ejecuta esta línea:
-- ------------------------------------------------------------
alter table usuarios_oficina add column if not exists soporte boolean not null default false;
-- update usuarios_oficina set soporte = true where lower(email) = lower('TU_EMAIL_DE_OFICINA');
