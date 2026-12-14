-- ============================================================
--  REGISTRO DE MOVIMIENTOS (auditoría)
--  SOLO PRUEBAS (el de la base real es registro_movimientos.sql en la raíz). Se aplica tras 03_seguridad.sql. Es seguro repetirlo.
--
--  Anota cada alta, cambio y borrado en las tablas de trabajo (OT, unidades, ajustes,
--  reservas, recuentos, usuarios, configuración…): cuándo, quién (lo envía la app en la
--  cabecera x-actor), qué registro y el antes/después de los campos que cambian.
--  Se borra solo lo de más de 2 meses.
-- ============================================================

create table if not exists registro_movimientos (
  id      bigserial primary key,
  at      timestamptz not null default now(),
  actor   text,                      -- quién (usuario de Oficina, puesto o encargado de Planta)
  app     text,                      -- oficina | planta
  tabla   text not null,
  op      text not null,             -- INSERT | UPDATE | DELETE
  clave   text,                      -- id de la fila (p. ej. OT00423-0017, OT00423)
  ot      text,                      -- OT relacionada, si la hay
  antes   jsonb,                     -- en UPDATE solo los campos que cambian
  despues jsonb
);
create index if not exists registro_mov_at_idx    on registro_movimientos (at desc);
create index if not exists registro_mov_ot_idx    on registro_movimientos (ot, at desc);
create index if not exists registro_mov_tabla_idx on registro_movimientos (tabla, at desc);

-- quita datos sensibles o enormes del registro
create or replace function reg_limpiar(j jsonb) returns jsonb language sql immutable as $$
  select coalesce(jsonb_object_agg(key, value), '{}'::jsonb)
  from jsonb_each(j)
  where key !~* '(pin|pass|hash|clave|token|secret)' and length(value::text) <= 500
$$;

create or replace function registrar_mov() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  h json; v_actor text; v_app text;
  o jsonb; n jsonb; c jsonb; ant jsonb; des jsonb;
begin
  begin h := current_setting('request.headers', true)::json; exception when others then h := null; end;
  v_actor := coalesce(nullif(h->>'x-actor', ''), 'desconocido');
  v_app   := nullif(h->>'x-app', '');
  if tg_op in ('UPDATE', 'DELETE') then o := reg_limpiar(to_jsonb(old)); end if;
  if tg_op in ('INSERT', 'UPDATE') then n := reg_limpiar(to_jsonb(new)); end if;
  c := coalesce(n, o);
  if tg_op = 'UPDATE' then
    select jsonb_object_agg(key, value) into des from jsonb_each(n) where o -> key is distinct from value;
    select jsonb_object_agg(key, o -> key) into ant from jsonb_each(o) where n -> key is distinct from value;
    if des is null and ant is null then return null; end if;      -- no cambió nada que se registre
  elsif tg_op = 'INSERT' then des := n;
  else ant := o;
  end if;
  begin
    insert into registro_movimientos (actor, app, tabla, op, clave, ot, antes, despues)
    values (v_actor, v_app, tg_table_name, tg_op,
            coalesce(c->>'id', c->>'ot', c->>'clave'),
            c->>'ot',
            ant, des);
  exception when others then null;   -- el registro nunca debe impedir una operación
  end;
  return null;
end $$;

-- engancha el registro a las tablas de trabajo (las que no existan se saltan)
do $$
declare t text;
begin
  foreach t in array array['ordenes','unidades','reservas','ajustes_inventario','recuentos','recuento_lineas',
    'consumos_sustituidos','partes_impresos','usuarios_oficina','usuarios','puestos_trabajo','turnos','paradas',
    'config','config_categorias','config_opciones','categorias_sin_nucleo','lotes_programa','modelos','productos',
    'tiempos_sku','turnos_plantilla']
  loop
    if to_regclass('public.' || t) is not null then
      execute format('drop trigger if exists trg_registro on public.%I', t);
      execute format('create trigger trg_registro after insert or update or delete on public.%I for each row execute function registrar_mov()', t);
    end if;
  end loop;
end $$;

-- limpieza: borra lo de más de 2 meses
create or replace function limpiar_registro() returns bigint
language plpgsql security definer set search_path = public as $$
declare n bigint;
begin
  delete from registro_movimientos where at < now() - interval '2 months';
  get diagnostics n = row_count;
  return n;
end $$;

-- se programa cada noche (si pg_cron no está disponible, la app lo hace al abrir el Registro)
do $$
begin
  create extension if not exists pg_cron;
  perform cron.unschedule(jobid) from cron.job where jobname = 'limpiar_registro';
  perform cron.schedule('limpiar_registro', '17 3 * * *', 'select public.limpiar_registro()');
exception when others then
  raise notice 'pg_cron no disponible: la limpieza la hará la aplicación';
end $$;

-- permisos: solo Oficina puede LEER el registro (lo escriben los disparadores)
revoke all on registro_movimientos from anon, authenticated;
grant select on registro_movimientos to authenticated;
grant usage, select on sequence registro_movimientos_id_seq to authenticated;
alter table registro_movimientos enable row level security;
drop policy if exists ver_oficina on registro_movimientos;
create policy ver_oficina on registro_movimientos for select to authenticated using (es_oficina());
grant execute on function limpiar_registro() to authenticated;
