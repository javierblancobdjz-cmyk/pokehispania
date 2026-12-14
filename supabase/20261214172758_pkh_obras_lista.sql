-- «Qué hay y qué falta» (decision de Javier 14-12-2026 18:27 Madrid): lista de todo lo pedido para el juego y su estado.
-- La rellena y mantiene el Mac (acceso de administrador) a partir de su cola; el creador la lee con pkh_panel_obras.
create table public.pkh_obras (
  id text primary key check (char_length(id) between 3 and 80),
  titulo text not null check (char_length(titulo) <= 60),
  resumen text not null default '' check (char_length(resumen) <= 200),
  estado text not null check (estado in ('para_todos','en_beta','en_marcha','pedido','parado')),
  motivo text not null default '' check (char_length(motivo) <= 300),
  pedido_en timestamptz,
  estado_desde timestamptz not null default now(),
  actualizado timestamptz not null default now()
);
comment on table public.pkh_obras is 'Lista «Qué hay y qué falta» del modo creador: un encargo de la cola por fila. La mantiene el Mac.';
alter table public.pkh_obras enable row level security;
revoke all on public.pkh_obras from anon, authenticated;

create or replace function public.pkh_panel_obras(p_nombre text, p_pin text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_estado text := public.pkh_panel_acceso(p_nombre, p_pin);
begin
  if v_estado <> 'ok' then return jsonb_build_object('estado', v_estado); end if;
  return jsonb_build_object('estado', 'ok',
    'puesto_al_dia', (select max(actualizado) from public.pkh_obras),
    'obras', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'titulo', titulo, 'resumen', resumen, 'estado', estado,
        'motivo', motivo, 'pedido_en', pedido_en, 'estado_desde', estado_desde)
      order by array_position(array['parado','en_beta','en_marcha','pedido','para_todos'], estado), estado_desde desc)
      from public.pkh_obras), '[]'::jsonb));
end $$;
revoke all on function public.pkh_panel_obras(text,text) from public;
grant execute on function public.pkh_panel_obras(text,text) to anon, authenticated;
