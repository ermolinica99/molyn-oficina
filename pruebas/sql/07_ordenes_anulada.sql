-- PRUEBAS: guarda quién anula una OT y por qué.
alter table ordenes add column if not exists anulada_por text;
alter table ordenes add column if not exists anulada_motivo text;
