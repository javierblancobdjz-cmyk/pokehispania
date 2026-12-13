create extension if not exists pgcrypto with schema extensions;

create table public.partidas (
  nombre text primary key check (char_length(nombre) between 2 and 12),
  nombre_visible text not null,
  pin_hash text not null,
  datos jsonb not null,
  fallos int not null default 0,
  bloqueada_hasta timestamptz,
  creada timestamptz not null default now(),
  actualizada timestamptz not null default now()
);
comment on table public.partidas is 'Partidas de Pokehispania: una por jugador, protegida por PIN cifrado. Solo se accede por las funciones pkh_guardar y pkh_cargar.';

alter table public.partidas enable row level security;
revoke all on public.partidas from anon, authenticated;

-- Comprueba nombre y PIN. Devuelve: 'ok', 'nuevo' (no existe), 'pin' (PIN equivocado), 'bloqueada', 'datos' (nombre o PIN mal formados).
create or replace function public.pkh_comprobar(p_nombre text, p_pin text)
returns text language plpgsql security definer set search_path = '' as $$
declare
  v_clave text := lower(btrim(coalesce(p_nombre, '')));
  v public.partidas%rowtype;
begin
  if char_length(v_clave) < 2 or char_length(v_clave) > 12 or coalesce(p_pin, '') !~ '^[0-9]{4}$' then
    return 'datos';
  end if;
  select * into v from public.partidas where nombre = v_clave;
  if not found then
    return 'nuevo';
  end if;
  if v.bloqueada_hasta is not null and v.bloqueada_hasta > now() then
    return 'bloqueada';
  end if;
  if v.pin_hash = extensions.crypt(p_pin, v.pin_hash) then
    update public.partidas set fallos = 0, bloqueada_hasta = null where nombre = v_clave;
    return 'ok';
  end if;
  update public.partidas
     set fallos = fallos + 1,
         bloqueada_hasta = case when fallos + 1 >= 8 then now() + interval '15 minutes' else null end
   where nombre = v_clave;
  return 'pin';
end $$;

-- Guarda la partida. La primera vez crea el jugador con ese PIN. Devuelve 'ok', 'pin', 'bloqueada', 'datos' o 'lleno'.
create or replace function public.pkh_guardar(p_nombre text, p_pin text, p_datos jsonb)
returns text language plpgsql security definer set search_path = '' as $$
declare
  v_clave text := lower(btrim(coalesce(p_nombre, '')));
  v_estado text;
begin
  if p_datos is null or jsonb_typeof(p_datos) <> 'object' or pg_column_size(p_datos) > 200000 then
    return 'datos';
  end if;
  v_estado := public.pkh_comprobar(p_nombre, p_pin);
  if v_estado = 'nuevo' then
    if (select count(*) from public.partidas) >= 300 then
      return 'lleno';
    end if;
    insert into public.partidas (nombre, nombre_visible, pin_hash, datos)
    values (v_clave, btrim(p_nombre), extensions.crypt(p_pin, extensions.gen_salt('bf')), p_datos);
    return 'ok';
  elsif v_estado = 'ok' then
    update public.partidas set datos = p_datos, actualizada = now() where nombre = v_clave;
    return 'ok';
  end if;
  return v_estado;
end $$;

-- Devuelve {"estado": "ok", "datos": {...}} o {"estado": "nuevo" | "pin" | "bloqueada" | "datos"}.
create or replace function public.pkh_cargar(p_nombre text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_estado text := public.pkh_comprobar(p_nombre, p_pin);
  v_datos jsonb;
begin
  if v_estado <> 'ok' then
    return jsonb_build_object('estado', v_estado);
  end if;
  select datos into v_datos from public.partidas where nombre = lower(btrim(p_nombre));
  return jsonb_build_object('estado', 'ok', 'datos', v_datos);
end $$;

revoke all on function public.pkh_comprobar(text, text) from public, anon, authenticated;
revoke all on function public.pkh_guardar(text, text, jsonb) from public;
revoke all on function public.pkh_cargar(text, text) from public;
grant execute on function public.pkh_guardar(text, text, jsonb) to anon;
grant execute on function public.pkh_cargar(text, text) to anon;
