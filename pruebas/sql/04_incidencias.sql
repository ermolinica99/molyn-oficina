-- ============================================================
--  04 · INCIDENCIAS (soporte técnico dentro de la aplicación)
--  Solo PRUEBAS. Se aplica DESPUÉS de 03_seguridad.sql (usa es_oficina / es_admin / es_planta).
--
--  Quién ve qué:
--   · cada persona (usuario de Oficina) o tablet (Planta) ve SOLO lo que ha enviado;
--   · un administrador ve todas y es el único que las gestiona (estado y respuesta).
-- ============================================================

create table if not exists incidencias (
  id            bigserial primary key,
  creada_at     timestamptz not null default now(),
  auth_uid      uuid not null default auth.uid(),          -- quién la envió (usuario de Oficina o tablet de Planta)
  origen        text not null check (origen in ('oficina', 'planta')),
  autor         text,                                      -- nombre de la persona o del puesto
  texto         text not null check (length(trim(texto)) > 0 and length(texto) <= 6000),
  contexto      jsonb not null default '{}'::jsonb,        -- pantalla, dispositivo, avisos, errores…
  captura       text check (captura is null or length(captura) <= 900000),  -- imagen reducida (data:image/jpeg;base64,…)
  estado        text not null default 'nueva' check (estado in ('nueva', 'en_revision', 'resuelta', 'no_posible', 'mas_datos')),
  respuesta     text,
  respondida_at timestamptz,
  actualizada_at timestamptz not null default now()
);
create index if not exists incidencias_estado_idx on incidencias (estado, creada_at desc);
create index if not exists incidencias_auth_idx on incidencias (auth_uid, creada_at desc);

revoke all on incidencias from anon;
grant select, insert, update, delete on incidencias to authenticated;
grant usage, select on sequence incidencias_id_seq to authenticated;
alter table incidencias enable row level security;
do $$
declare p record;
begin
  for p in select policyname from pg_policies where schemaname = 'public' and tablename = 'incidencias' loop
    execute format('drop policy %I on public.incidencias', p.policyname);
  end loop;
end $$;

-- ver: las tuyas (o todas si eres administrador)
create policy ver_propias_o_admin on public.incidencias for select to authenticated
  using (auth_uid = auth.uid() or es_admin());
-- enviar: cualquier usuario de Oficina o tablet autorizada, siempre como "nueva" y a su nombre
create policy enviar on public.incidencias for insert to authenticated
  with check ((es_oficina() or es_planta()) and auth_uid = auth.uid() and estado = 'nueva' and respuesta is null);
-- gestionar: solo un administrador
create policy admin_cambiar on public.incidencias for update to authenticated using (es_admin()) with check (es_admin());
create policy admin_borrar on public.incidencias for delete to authenticated using (es_admin());

-- Quien la envió puede AÑADIR información (por ejemplo cuando se le ha pedido "más datos").
-- No puede tocar nada más: ni el estado (salvo volver a "nueva" si estaba en "más datos") ni la respuesta.
create or replace function incidencia_anadir(p_id bigint, p_texto text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if coalesce(trim(p_texto), '') = '' then raise exception 'Escribe algo'; end if;
  update incidencias
     set texto = left(texto || E'\n\n— Añadido el ' || to_char(now() at time zone 'Europe/Madrid', 'DD/MM/YYYY HH24:MI') || E':\n' || trim(p_texto), 6000),
         estado = case when estado = 'mas_datos' then 'nueva' else estado end,
         actualizada_at = now()
   where id = p_id and auth_uid = auth.uid();
  if not found then raise exception 'Incidencia no encontrada'; end if;
end $$;
grant execute on function incidencia_anadir(bigint, text) to authenticated;
