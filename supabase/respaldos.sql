-- Puntos de restauración del calendario de asistencia IPS.
-- Ejecutar una vez en el SQL Editor de Supabase (después de calendario.sql).

create table if not exists public.calendario_respaldos (
  id bigint generated always as identity primary key,
  created_at timestamptz not null default now(),
  etiqueta text not null check (char_length(etiqueta) between 1 and 120),
  automatico boolean not null default false,
  data jsonb not null
);

alter table public.calendario_respaldos enable row level security;

drop policy if exists "lectura publica" on public.calendario_respaldos;
create policy "lectura publica" on public.calendario_respaldos
  for select to anon, authenticated using (true);

-- Sin políticas de escritura: solo las funciones con clave crean o restauran.

-- Guarda una copia del estado actual (colaboradores + configuración).
-- Conserva los 60 puntos más recientes.
create or replace function public.calendario_crear_respaldo(p_clave text, p_etiqueta text, p_automatico boolean default false)
returns bigint
language plpgsql security definer set search_path = ''
as $$
declare
  v_id bigint;
begin
  if not public.calendario_clave_ok(p_clave) then
    raise exception 'clave incorrecta' using errcode = '28000';
  end if;
  insert into public.calendario_respaldos (etiqueta, automatico, data)
  values (
    left(coalesce(nullif(trim(p_etiqueta), ''), 'Punto de restauración'), 120),
    coalesce(p_automatico, false),
    jsonb_build_object(
      'colaboradores', (select coalesce(jsonb_object_agg(id, data), '{}'::jsonb) from public.calendario_colaboradores),
      'config', (select data from public.calendario_config where id = 'main')
    )
  )
  returning id into v_id;

  delete from public.calendario_respaldos
  where id not in (select id from public.calendario_respaldos order by created_at desc, id desc limit 60);

  return v_id;
end;
$$;

-- Vuelve al estado de un punto. Antes guarda el estado actual, para poder deshacerlo.
create or replace function public.calendario_restaurar(p_clave text, p_id bigint)
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  v_data jsonb;
  v_etiqueta text;
begin
  if not public.calendario_clave_ok(p_clave) then
    raise exception 'clave incorrecta' using errcode = '28000';
  end if;
  select data, etiqueta into v_data, v_etiqueta from public.calendario_respaldos where id = p_id;
  if v_data is null then
    raise exception 'punto de restauración no encontrado' using errcode = 'P0002';
  end if;

  perform public.calendario_crear_respaldo(p_clave, 'Antes de restaurar «' || v_etiqueta || '»', true);

  delete from public.calendario_colaboradores where true;
  insert into public.calendario_colaboradores (id, data, updated_at)
  select key, value, now() from jsonb_each(coalesce(v_data->'colaboradores', '{}'::jsonb));

  if v_data->'config' is not null and jsonb_typeof(v_data->'config') = 'object' then
    insert into public.calendario_config (id, data, updated_at)
    values ('main', v_data->'config', now())
    on conflict (id) do update set data = excluded.data, updated_at = now();
  end if;
end;
$$;

revoke all on function public.calendario_crear_respaldo(text, text, boolean) from public;
revoke all on function public.calendario_restaurar(text, bigint) from public;
grant execute on function public.calendario_crear_respaldo(text, text, boolean) to anon, authenticated;
grant execute on function public.calendario_restaurar(text, bigint) to anon, authenticated;

do $$
begin
  alter publication supabase_realtime add table public.calendario_respaldos;
exception when duplicate_object then null;
end $$;
