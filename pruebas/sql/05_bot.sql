-- ============================================================
--  05 · Asistente de soporte: cupo diario de preguntas (solo PRUEBAS; después de 03 y 04)
--  La función soporte-bot llama a bot_cupo() con la sesión del usuario: solo Oficina o tablets autorizadas,
--  y un máximo de preguntas por persona/tablet y por día (y un máximo total), para controlar el coste.
-- ============================================================
create table if not exists bot_uso (
  auth_uid uuid not null,
  dia date not null default current_date,
  n int not null default 0,
  primary key (auth_uid, dia)
);
alter table bot_uso enable row level security;   -- sin políticas: solo bot_cupo() la toca
revoke all on bot_uso from anon, authenticated;

create or replace function bot_cupo() returns json
language plpgsql security definer set search_path = public as $$
declare v_n int; v_total int;
  c_persona constant int := 40;    -- preguntas por usuario/tablet y día
  c_total   constant int := 400;   -- preguntas entre todos, por día
begin
  if not (es_oficina() or es_planta()) then raise exception 'No autorizado'; end if;
  select coalesce(sum(n), 0) into v_total from bot_uso where dia = current_date;
  if v_total >= c_total then return json_build_object('ok', false, 'motivo', 'total'); end if;
  insert into bot_uso(auth_uid, dia, n) values (auth.uid(), current_date, 1)
    on conflict (auth_uid, dia) do update set n = bot_uso.n + 1 returning n into v_n;
  if v_n > c_persona then return json_build_object('ok', false, 'motivo', 'persona'); end if;
  return json_build_object('ok', true, 'usadas', v_n, 'limite', c_persona);
end $$;
grant execute on function bot_cupo() to authenticated;
