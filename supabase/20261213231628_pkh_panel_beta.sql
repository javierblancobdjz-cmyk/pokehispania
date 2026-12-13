-- Copia de la migración «pkh_panel_beta» (versión 20261213231628), creada por el coordinador en Supabase.
-- Panel de la beta (decision de Javier 14-12-2026 00:15 Madrid): el creador decide por cada cambio de la beta
-- «vale» o «a_corregir» (con nota) y, cuando todo esta en «vale», pide pasar la beta a todos.
-- El juego solo usa las funciones pkh_panel_* (nombre + PIN + marca creador). El Mac escribe pkh_cambios y lee
-- pkh_decisiones con su acceso de administrador; anon y authenticated no tocan las tablas.

create table public.pkh_cambios (
  id text primary key check (char_length(id) between 3 and 80),
  titulo text not null check (char_length(titulo) <= 60),
  resumen text not null default '' check (char_length(resumen) <= 400),
  aviso text not null default '' check (char_length(aviso) <= 300),
  sello_beta text not null default '',
  en_beta_desde timestamptz not null default now(),
  estado text not null default 'por_mirar' check (estado in ('por_mirar','vale','a_corregir','pasado')),
  vueltas int not null default 0,
  nota text not null default '' check (char_length(nota) <= 500),
  decidido_por text,
  decidido_en timestamptz,
  actualizado timestamptz not null default now()
);
comment on table public.pkh_cambios is 'Cambios publicados en la version beta y aun no para todos. Los da de alta el Mac al publicar en beta; el creador decide desde el panel (pkh_panel_*).';

create table public.pkh_decisiones (
  id bigint generated always as identity primary key,
  tipo text not null check (tipo in ('vale','a_corregir','pasar_a_todos')),
  cambio_id text references public.pkh_cambios(id) on delete set null,
  cambios jsonb not null default '[]'::jsonb,
  nota text not null default '',
  decidido_por text not null,
  decidido_en timestamptz not null default now(),
  atendida_en timestamptz,
  atendida_por text,
  resultado text
);
comment on table public.pkh_decisiones is 'Decisiones del creador tomadas en el panel de la beta, para que el Mac las atienda. Solo se anaden; el Mac rellena atendida_en, atendida_por y resultado.';

alter table public.pkh_cambios enable row level security;
alter table public.pkh_decisiones enable row level security;
revoke all on public.pkh_cambios, public.pkh_decisiones from anon, authenticated;

-- Comprueba nombre + PIN y la marca de creador. Devuelve 'ok' o el motivo.
create or replace function public.pkh_panel_acceso(p_nombre text, p_pin text)
returns text language plpgsql security definer set search_path = '' as $$
declare v_estado text := public.pkh_comprobar(p_nombre, p_pin);
begin
  if v_estado <> 'ok' then return v_estado; end if;
  if not exists (select 1 from public.partidas where nombre = lower(btrim(p_nombre)) and creador) then
    return 'no_creador';
  end if;
  return 'ok';
end $$;
revoke all on function public.pkh_panel_acceso(text,text) from public, anon, authenticated;

create or replace function public.pkh_panel_lista(p_nombre text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  return jsonb_build_object(
    'estado', 'ok',
    'cambios', coalesce((select jsonb_agg(jsonb_build_object(
        'id', id, 'titulo', titulo, 'resumen', resumen, 'aviso', aviso, 'sello_beta', sello_beta,
        'en_beta_desde', en_beta_desde, 'estado', estado, 'vueltas', vueltas, 'nota', nota,
        'decidido_en', decidido_en) order by en_beta_desde)
      from public.pkh_cambios where estado <> 'pasado'), '[]'::jsonb),
    'paso_pendiente', exists (select 1 from public.pkh_decisiones where tipo = 'pasar_a_todos' and atendida_en is null),
    'ultimo_paso', (select max(atendida_en) from public.pkh_decisiones where tipo = 'pasar_a_todos' and resultado = 'hecho')
  );
end $$;

create or replace function public.pkh_panel_decidir(p_nombre text, p_pin text, p_cambio text, p_veredicto text, p_nota text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
  v_quien text := lower(btrim(coalesce(p_nombre, '')));
  v_nota text := left(btrim(coalesce(p_nota, '')), 500);
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  if p_veredicto not in ('vale','a_corregir') then return jsonb_build_object('estado', 'veredicto'); end if;
  if p_veredicto = 'a_corregir' and char_length(v_nota) < 3 then return jsonb_build_object('estado', 'falta_nota'); end if;
  update public.pkh_cambios
     set estado = p_veredicto, nota = case when p_veredicto = 'a_corregir' then v_nota else '' end,
         decidido_por = v_quien, decidido_en = now(), actualizado = now()
   where id = p_cambio and estado <> 'pasado';
  if not found then return jsonb_build_object('estado', 'no_existe'); end if;
  insert into public.pkh_decisiones (tipo, cambio_id, nota, decidido_por) values (p_veredicto, p_cambio, v_nota, v_quien);
  return jsonb_build_object('estado', 'ok');
end $$;

create or replace function public.pkh_panel_pasar_a_todos(p_nombre text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
  v_quien text := lower(btrim(coalesce(p_nombre, '')));
  v_ids jsonb;
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  if exists (select 1 from public.pkh_decisiones where tipo = 'pasar_a_todos' and atendida_en is null) then
    return jsonb_build_object('estado', 'ya_pedido');
  end if;
  if exists (select 1 from public.pkh_cambios where estado in ('por_mirar','a_corregir')) then
    return jsonb_build_object('estado', 'faltan_vales');
  end if;
  select jsonb_agg(id order by en_beta_desde) into v_ids from public.pkh_cambios where estado = 'vale';
  if v_ids is null then return jsonb_build_object('estado', 'nada'); end if;
  insert into public.pkh_decisiones (tipo, cambios, decidido_por) values ('pasar_a_todos', v_ids, v_quien);
  return jsonb_build_object('estado', 'ok', 'cambios', v_ids);
end $$;

revoke all on function public.pkh_panel_lista(text,text) from public;
revoke all on function public.pkh_panel_decidir(text,text,text,text,text) from public;
revoke all on function public.pkh_panel_pasar_a_todos(text,text) from public;
grant execute on function public.pkh_panel_lista(text,text) to anon, authenticated;
grant execute on function public.pkh_panel_decidir(text,text,text,text,text) to anon, authenticated;
grant execute on function public.pkh_panel_pasar_a_todos(text,text) to anon, authenticated;
