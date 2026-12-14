-- Instancias del Ayuntamiento (decision de Javier 14-12-2026 16:49 Madrid): cualquier jugador entrega en la ventanilla
-- del Ayuntamiento de Badajoz una «instancia» (me gusta / algo falla / pido algo). Firmada con su partida (nombre+PIN)
-- o anonima. El creador las lee en el panel de la beta y puede mandarlas al Mac como nota suya.

create table public.pkh_instancias (
  id bigint generated always as identity primary key,
  asunto text not null check (asunto in ('me_gusta','algo_falla','pido_algo')),
  texto text not null check (char_length(texto) between 3 and 500),
  firma text,  -- nombre de la partida (clave) o null = anonimo
  firma_visible text,
  mapa text not null default '' check (char_length(mapa) <= 60),
  sello_version text not null default '' check (char_length(sello_version) <= 40),
  creada timestamptz not null default now(),
  leida boolean not null default false,
  al_mac_nota bigint references public.pkh_notas(id) on delete set null
);
comment on table public.pkh_instancias is 'Comentarios de jugadores entregados en la ventanilla del Ayuntamiento. Solo por pkh_instancia_entregar; las lee el creador con pkh_panel_instancias.';
create index pkh_instancias_creada on public.pkh_instancias (creada desc);
alter table public.pkh_instancias enable row level security;
revoke all on public.pkh_instancias from anon, authenticated;

alter table public.pkh_notas drop constraint if exists pkh_notas_tipo_check;
alter table public.pkh_notas add constraint pkh_notas_tipo_check check (tipo in ('mal','frase','mapa','instancia'));

create or replace function public.pkh_instancia_entregar(p_nombre text, p_pin text, p_asunto text, p_texto text, p_mapa text, p_sello text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_texto text := btrim(coalesce(p_texto, ''));
  v_firma text;
  v_visible text;
  v_estado text;
begin
  if p_asunto not in ('me_gusta','algo_falla','pido_algo') then return jsonb_build_object('estado', 'asunto'); end if;
  if char_length(v_texto) < 3 then return jsonb_build_object('estado', 'corto'); end if;
  if char_length(v_texto) > 500 then return jsonb_build_object('estado', 'largo'); end if;
  if coalesce(btrim(p_nombre), '') <> '' then
    v_estado := public.pkh_comprobar(p_nombre, p_pin);
    if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
    v_firma := lower(btrim(p_nombre));
    select coalesce(nombre_visible, nombre) into v_visible from public.partidas where nombre = v_firma;
    if (select count(*) from public.pkh_instancias where firma = v_firma and creada > now() - interval '1 day') >= 5 then
      return jsonb_build_object('estado', 'cupo');
    end if;
  else
    if (select count(*) from public.pkh_instancias where firma is null and creada > now() - interval '1 day') >= 100 then
      return jsonb_build_object('estado', 'cupo');
    end if;
  end if;
  if (select count(*) from public.pkh_instancias where creada > now() - interval '1 day') >= 300 then
    return jsonb_build_object('estado', 'cupo');
  end if;
  insert into public.pkh_instancias (asunto, texto, firma, firma_visible, mapa, sello_version)
  values (p_asunto, v_texto, v_firma, v_visible, left(coalesce(p_mapa, ''), 60), left(coalesce(p_sello, ''), 40));
  return jsonb_build_object('estado', 'ok');
end $$;

create or replace function public.pkh_panel_instancias(p_nombre text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  return jsonb_build_object('estado', 'ok',
    'nuevas', (select count(*) from public.pkh_instancias where not leida),
    'instancias', coalesce((select jsonb_agg(i order by i.creada desc) from (
      select id, asunto, texto, coalesce(firma_visible, 'Anónimo') as firma, mapa, sello_version, creada, leida, al_mac_nota
        from public.pkh_instancias order by creada desc limit 60) i), '[]'::jsonb));
end $$;

create or replace function public.pkh_panel_instancia_marcar(p_nombre text, p_pin text, p_id bigint, p_accion text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
  v_quien text := lower(btrim(coalesce(p_nombre, '')));
  i public.pkh_instancias%rowtype;
  v_nota bigint;
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  select * into i from public.pkh_instancias where id = p_id;
  if not found then return jsonb_build_object('estado', 'no_existe'); end if;
  if p_accion = 'leido' then
    update public.pkh_instancias set leida = true where id = p_id;
  elsif p_accion = 'al_mac' then
    if i.al_mac_nota is not null then return jsonb_build_object('estado', 'ya_mandada'); end if;
    insert into public.pkh_notas (tipo, mapa, contexto, texto, decidido_por)
    values ('instancia', i.mapa, jsonb_build_object('instancia_id', i.id, 'asunto', i.asunto, 'firma', coalesce(i.firma_visible, 'Anónimo'), 'sello_version', i.sello_version),
            left('Instancia de un jugador (' || i.asunto || '): ' || i.texto, 1000), v_quien)
    returning id into v_nota;
    update public.pkh_instancias set leida = true, al_mac_nota = v_nota where id = p_id;
  else
    return jsonb_build_object('estado', 'accion');
  end if;
  return jsonb_build_object('estado', 'ok');
end $$;

revoke all on function public.pkh_instancia_entregar(text,text,text,text,text,text) from public;
revoke all on function public.pkh_panel_instancias(text,text) from public;
revoke all on function public.pkh_panel_instancia_marcar(text,text,bigint,text) from public;
grant execute on function public.pkh_instancia_entregar(text,text,text,text,text,text) to anon, authenticated;
grant execute on function public.pkh_panel_instancias(text,text) to anon, authenticated;
grant execute on function public.pkh_panel_instancia_marcar(text,text,bigint,text) to anon, authenticated;
