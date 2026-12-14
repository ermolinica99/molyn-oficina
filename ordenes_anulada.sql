-- Guarda quién anula una OT y por qué (se ve en Órdenes de trabajo, bajo el número de OT).
-- Ejecutar en el SQL Editor del Supabase REAL. Es seguro repetirlo.
alter table ordenes add column if not exists anulada_por text;
alter table ordenes add column if not exists anulada_motivo text;
