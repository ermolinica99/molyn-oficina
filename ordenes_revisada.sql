-- ============================================================
--  MOLYN · OT «revisadas» (avisos de OT sin fabricar) · BASE REAL
--  Ejecutar en el Editor SQL de Supabase. Se puede ejecutar más de una vez.
--
--  Cuando una OT lleva más de 7 días sin fabricar, la app avisa a Oficina. Quien la revisa puede marcarla
--  «Revisada, sigue en curso» con una nota: no se vuelve a avisar hasta 7 días después. Esto guarda ese
--  «hasta cuándo» y la nota. Sin estas columnas los avisos funcionan igual, pero no se puede marcar como revisada.
-- ============================================================
alter table ordenes add column if not exists revisada_hasta timestamptz;
alter table ordenes add column if not exists revisada_nota text;
