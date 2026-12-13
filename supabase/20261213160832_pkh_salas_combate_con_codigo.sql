-- Salas de dos jugadores con código corto (combate amistoso e intercambio entre móviles).
-- No toca la tabla partidas. Sin acceso directo a las tablas: solo por las funciones pkh_sala_*.
create table public.pkh_salas (
  codigo text primary key,
  token_a text not null,
  token_b text,
  nombre_a text not null,
  nombre_b text,
  creada timestamptz not null default now(),
  visto_a timestamptz not null default now(),
  visto_b timestamptz,
  cerrada boolean not null default false
);
create table public.pkh_mensajes (
  id bigint generated always as identity primary key,
  codigo text not null references public.pkh_salas(codigo) on delete cascade,
  para text not null check (para in ('a','b')),
  tipo text not null,
  datos jsonb not null,
  creado timestamptz not null default now()
);
create index pkh_mensajes_sala on public.pkh_mensajes (codigo, para, id);
alter table public.pkh_salas enable row level security;
alter table public.pkh_mensajes enable row level security;
revoke all on public.pkh_salas, public.pkh_mensajes from anon, authenticated;

create function public.pkh_sala_crear(p_nombre text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_abc constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_codigo text;
  v_token text := replace(gen_random_uuid()::text, '-', '');
  v_i int;
begin
  -- Las salas duran tres horas; las viejas se quitan solas (son salas, no partidas).
  delete from public.pkh_salas where creada < now() - interval '3 hours';
  if (select count(*) from public.pkh_salas) >= 200 then
    return jsonb_build_object('estado', 'lleno');
  end if;
  loop
    v_codigo := '';
    for v_i in 1..4 loop
      v_codigo := v_codigo || substr(v_abc, 1 + floor(random() * 32)::int, 1);
    end loop;
    exit when not exists (select 1 from public.pkh_salas where codigo = v_codigo);
  end loop;
  insert into public.pkh_salas (codigo, token_a, nombre_a)
  values (v_codigo, v_token, left(coalesce(nullif(btrim(p_nombre), ''), 'Viajero'), 14));
  return jsonb_build_object('estado', 'ok', 'codigo', v_codigo, 'token', v_token);
end $$;

create function public.pkh_sala_unirse(p_codigo text, p_nombre text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v public.pkh_salas%rowtype;
  v_token text := replace(gen_random_uuid()::text, '-', '');
begin
  select * into v from public.pkh_salas
   where codigo = upper(btrim(coalesce(p_codigo, ''))) for update;
  if not found or v.cerrada or v.creada < now() - interval '3 hours' then
    return jsonb_build_object('estado', 'no_existe');
  end if;
  if v.token_b is not null then
    return jsonb_build_object('estado', 'llena');
  end if;
  update public.pkh_salas
     set token_b = v_token, visto_b = now(),
         nombre_b = left(coalesce(nullif(btrim(p_nombre), ''), 'Viajero'), 14)
   where codigo = v.codigo;
  return jsonb_build_object('estado', 'ok', 'codigo', v.codigo, 'token', v_token, 'rival', v.nombre_a);
end $$;

create function public.pkh_sala_enviar(p_codigo text, p_token text, p_tipo text, p_datos jsonb) returns text
language plpgsql security definer set search_path = '' as $$
declare
  v public.pkh_salas%rowtype;
  v_para text;
begin
  select * into v from public.pkh_salas where codigo = p_codigo;
  if not found or v.cerrada then return 'cerrada'; end if;
  if p_token = v.token_a then v_para := 'b';
  elsif p_token = v.token_b then v_para := 'a';
  else return 'cerrada'; end if;
  if octet_length(coalesce(p_datos, '{}'::jsonb)::text) > 60000 or length(coalesce(p_tipo, '')) not between 1 and 20 then
    return 'datos';
  end if;
  if (select count(*) from public.pkh_mensajes where codigo = p_codigo) >= 3000 then
    return 'lleno';
  end if;
  insert into public.pkh_mensajes (codigo, para, tipo, datos)
  values (p_codigo, v_para, p_tipo, coalesce(p_datos, '{}'::jsonb));
  return 'ok';
end $$;

create function public.pkh_sala_recibir(p_codigo text, p_token text, p_desde bigint) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v public.pkh_salas%rowtype;
  v_soy text;
  v_mensajes jsonb;
begin
  select * into v from public.pkh_salas where codigo = p_codigo;
  if not found then return jsonb_build_object('estado', 'cerrada'); end if;
  if p_token = v.token_a then v_soy := 'a';
  elsif p_token = v.token_b then v_soy := 'b';
  else return jsonb_build_object('estado', 'cerrada'); end if;
  if v_soy = 'a' then
    update public.pkh_salas set visto_a = now() where codigo = p_codigo;
  else
    update public.pkh_salas set visto_b = now() where codigo = p_codigo;
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', m.id, 'tipo', m.tipo, 'datos', m.datos) order by m.id), '[]'::jsonb)
    into v_mensajes
    from public.pkh_mensajes m
   where m.codigo = p_codigo and m.para = v_soy and m.id > coalesce(p_desde, 0);
  return jsonb_build_object(
    'estado', case when v.cerrada then 'cerrada' else 'ok' end,
    'rival', case when v_soy = 'a' then v.nombre_b else v.nombre_a end,
    'hace', case when v_soy = 'a' then extract(epoch from now() - v.visto_b) else extract(epoch from now() - v.visto_a) end,
    'mensajes', v_mensajes);
end $$;

create function public.pkh_sala_cerrar(p_codigo text, p_token text) returns text
language plpgsql security definer set search_path = '' as $$
begin
  update public.pkh_salas set cerrada = true
   where codigo = p_codigo and p_token in (token_a, token_b);
  return 'ok';
end $$;

revoke all on function public.pkh_sala_crear(text), public.pkh_sala_unirse(text, text), public.pkh_sala_enviar(text, text, text, jsonb), public.pkh_sala_recibir(text, text, bigint), public.pkh_sala_cerrar(text, text) from public;
grant execute on function public.pkh_sala_crear(text), public.pkh_sala_unirse(text, text), public.pkh_sala_enviar(text, text, text, jsonb), public.pkh_sala_recibir(text, text, bigint), public.pkh_sala_cerrar(text, text) to anon, authenticated;
