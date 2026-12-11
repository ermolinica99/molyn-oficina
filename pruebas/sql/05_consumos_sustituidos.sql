-- ============================================================
--  05 · Etiquetas sustituidas en el consumo (solo PRUEBAS; después de 03_seguridad.sql)
--  Cuando en Planta se escanea una etiqueta que ya no existe (p. ej. una sobrante que se quitó de la OT) y el
--  encargado acepta consumir en su lugar otra unidad de la misma OT, se guarda aquí qué etiqueta se escaneó y qué
--  unidad se consumió. Oficina lo ve en Aprobaciones.
-- ============================================================
create table if not exists consumos_sustituidos (
  id         bigserial primary key,
  created_at timestamptz not null default now(),
  etiqueta   text not null,      -- la etiqueta escaneada, que ya no existe
  unidad_id  text not null,      -- la unidad que se consumió en su lugar
  ot         text,
  sku        text,
  usuario    text
);
create index if not exists consumos_sustituidos_idx on consumos_sustituidos (created_at desc);

revoke all on consumos_sustituidos from anon;
grant select, insert, update, delete on consumos_sustituidos to authenticated;
grant usage, select on sequence consumos_sustituidos_id_seq to authenticated;
alter table consumos_sustituidos enable row level security;
do $$
declare p record;
begin
  for p in select policyname from pg_policies where schemaname = 'public' and tablename = 'consumos_sustituidos' loop
    execute format('drop policy %I on public.consumos_sustituidos', p.policyname);
  end loop;
end $$;
create policy oficina_todo on public.consumos_sustituidos for all to authenticated using (es_oficina()) with check (es_oficina());
create policy planta_crear on public.consumos_sustituidos for insert to authenticated with check (es_planta());
