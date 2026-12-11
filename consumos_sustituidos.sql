-- ============================================================
--  05 · Etiquetas sustituidas en el consumo · BASE REAL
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

alter table consumos_sustituidos enable row level security;
do $$
declare t text := 'consumos_sustituidos';
begin
  execute format('drop policy if exists "anon_select" on public.%I', t);
  execute format('create policy "anon_select" on public.%I for select to anon using (true)', t);
  execute format('drop policy if exists "anon_insert" on public.%I', t);
  execute format('create policy "anon_insert" on public.%I for insert to anon with check (true)', t);
end $$;
grant select, insert on consumos_sustituidos to anon;
grant usage, select on sequence consumos_sustituidos_id_seq to anon;
