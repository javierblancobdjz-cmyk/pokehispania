-- Copia de la migración «pkh_notas_creador» (versión 20261213231933), creada por el coordinador en Supabase.
-- Herramientas del creador en la beta (decision de Javier 14-12-2026 00:19 Madrid): «Esto esta mal» (foto + nota),
-- «Cambiar frase» y editor de mapas. El juego solo usa pkh_nota_enviar, pkh_panel_notas y pkh_panel_nota_foto
-- (nombre + PIN + creador=true). El Mac lee y atiende pkh_notas con su acceso de administrador.

create table public.pkh_notas (
  id bigint generated always as identity primary key,
  tipo text not null check (tipo in ('mal','frase','mapa')),
  mapa text not null default '' check (char_length(mapa) <= 60),
  x int, y int,
  contexto jsonb not null default '{}'::jsonb,
  texto text not null default '' check (char_length(texto) <= 1000),
  cambios jsonb not null default '[]'::jsonb,
  foto text check (foto is null or char_length(foto) <= 400000),
  sello_beta text not null default '' check (char_length(sello_beta) <= 40),
  decidido_por text not null,
  decidido_en timestamptz not null default now(),
  estado text not null default 'enviada' check (estado in ('enviada','en_curso','en_beta','descartada')),
  respuesta text not null default '',
  atendida_en timestamptz,
  atendida_por text
);
comment on table public.pkh_notas is 'Notas del creador desde la beta (esto esta mal, cambiar frase, editor de mapas). Son decisiones de Javier para el Mac; el Mac pone estado, respuesta y atendida_*.';
alter table public.pkh_notas enable row level security;
revoke all on public.pkh_notas from anon, authenticated;
alter table public.pkh_decisiones drop constraint if exists pkh_decisiones_tipo_check;
alter table public.pkh_decisiones add constraint pkh_decisiones_tipo_check check (tipo in ('vale','a_corregir','pasar_a_todos'));

create or replace function public.pkh_nota_enviar(p_nombre text, p_pin text, p_tipo text, p_datos jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
  v_quien text := lower(btrim(coalesce(p_nombre, '')));
  v_d jsonb := coalesce(p_datos, '{}'::jsonb);
  v_texto text := left(btrim(coalesce(v_d->>'texto', '')), 1000);
  v_cambios jsonb := coalesce(v_d->'cambios', '[]'::jsonb);
  v_foto text := v_d->>'foto';
  v_id bigint;
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  if p_tipo not in ('mal','frase','mapa') then return jsonb_build_object('estado', 'tipo'); end if;
  if p_tipo in ('mal','frase') and char_length(v_texto) < 3 then return jsonb_build_object('estado', 'falta_texto'); end if;
  if p_tipo = 'mapa' and (jsonb_typeof(v_cambios) <> 'array' or jsonb_array_length(v_cambios) = 0 or jsonb_array_length(v_cambios) > 400) then
    return jsonb_build_object('estado', 'cambios');
  end if;
  if v_foto is not null and char_length(v_foto) > 400000 then return jsonb_build_object('estado', 'foto_grande'); end if;
  if (select count(*) from public.pkh_notas where decidido_en > now() - interval '1 day') >= 200 then
    return jsonb_build_object('estado', 'demasiadas');
  end if;
  insert into public.pkh_notas (tipo, mapa, x, y, contexto, texto, cambios, foto, sello_beta, decidido_por)
  values (p_tipo, left(coalesce(v_d->>'mapa', ''), 60),
          case when jsonb_typeof(v_d->'x') = 'number' then (v_d->>'x')::numeric::int end,
          case when jsonb_typeof(v_d->'y') = 'number' then (v_d->>'y')::numeric::int end,
          case when jsonb_typeof(v_d->'contexto') = 'object' then v_d->'contexto' else '{}'::jsonb end,
          v_texto, case when p_tipo = 'mapa' then v_cambios else '[]'::jsonb end, v_foto,
          left(coalesce(v_d->>'sello_beta', ''), 40), v_quien)
  returning id into v_id;
  return jsonb_build_object('estado', 'ok', 'id', v_id);
end $$;

create or replace function public.pkh_panel_notas(p_nombre text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  return jsonb_build_object('estado', 'ok', 'notas', coalesce((select jsonb_agg(n order by n.decidido_en desc) from (
    select id, tipo, mapa, x, y, contexto, texto, jsonb_array_length(cambios) as n_cambios, foto is not null as tiene_foto,
           decidido_en, estado, respuesta, atendida_en
      from public.pkh_notas order by decidido_en desc limit 40) n), '[]'::jsonb));
end $$;

create or replace function public.pkh_panel_nota_foto(p_nombre text, p_pin text, p_id bigint)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  return jsonb_build_object('estado', 'ok', 'foto', (select foto from public.pkh_notas where id = p_id));
end $$;

revoke all on function public.pkh_nota_enviar(text,text,text,jsonb) from public;
revoke all on function public.pkh_panel_notas(text,text) from public;
revoke all on function public.pkh_panel_nota_foto(text,text,bigint) from public;
grant execute on function public.pkh_nota_enviar(text,text,text,jsonb) to anon, authenticated;
grant execute on function public.pkh_panel_notas(text,text) to anon, authenticated;
grant execute on function public.pkh_panel_nota_foto(text,text,bigint) to anon, authenticated;
