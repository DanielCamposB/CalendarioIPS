-- Calendario de asistencia IPS: base de datos compartida en Supabase.
-- Lectura pública (cualquiera con el enlace ve el calendario).
-- Escritura solo con clave, a través de funciones que la verifican.

create extension if not exists pgcrypto with schema extensions;

-- Datos visibles
create table if not exists public.calendario_colaboradores (
  id text primary key check (id ~ '^[A-Za-z0-9_-]{1,64}$'),
  data jsonb not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.calendario_config (
  id text primary key default 'main' check (id = 'main'),
  data jsonb not null,
  updated_at timestamptz not null default now()
);

alter table public.calendario_colaboradores enable row level security;
alter table public.calendario_config enable row level security;

drop policy if exists "lectura publica" on public.calendario_colaboradores;
create policy "lectura publica" on public.calendario_colaboradores
  for select to anon, authenticated using (true);

drop policy if exists "lectura publica" on public.calendario_config;
create policy "lectura publica" on public.calendario_config
  for select to anon, authenticated using (true);

-- Sin políticas de insert/update/delete: nadie escribe directo en las tablas.

-- Clave de edición (hash bcrypt), fuera del alcance de la API
create schema if not exists privado;
revoke all on schema privado from public, anon, authenticated;

create table if not exists privado.calendario_clave (
  id int primary key default 1 check (id = 1),
  hash text not null
);

-- Funciones de escritura (verifican la clave)
create or replace function public.calendario_clave_ok(p_clave text)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from privado.calendario_clave c
    where c.hash = extensions.crypt(coalesce(p_clave, ''), c.hash)
  );
$$;

create or replace function public.calendario_guardar_colaborador(p_clave text, p_id text, p_data jsonb)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.calendario_clave_ok(p_clave) then
    raise exception 'clave incorrecta' using errcode = '28000';
  end if;
  insert into public.calendario_colaboradores (id, data, updated_at)
  values (p_id, p_data, now())
  on conflict (id) do update set data = excluded.data, updated_at = now();
end;
$$;

create or replace function public.calendario_borrar_colaborador(p_clave text, p_id text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.calendario_clave_ok(p_clave) then
    raise exception 'clave incorrecta' using errcode = '28000';
  end if;
  delete from public.calendario_colaboradores where id = p_id;
end;
$$;

create or replace function public.calendario_guardar_config(p_clave text, p_data jsonb)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not public.calendario_clave_ok(p_clave) then
    raise exception 'clave incorrecta' using errcode = '28000';
  end if;
  insert into public.calendario_config (id, data, updated_at)
  values ('main', p_data, now())
  on conflict (id) do update set data = excluded.data, updated_at = now();
end;
$$;

revoke all on function public.calendario_clave_ok(text) from public;
revoke all on function public.calendario_guardar_colaborador(text, text, jsonb) from public;
revoke all on function public.calendario_borrar_colaborador(text, text) from public;
revoke all on function public.calendario_guardar_config(text, jsonb) from public;
grant execute on function public.calendario_clave_ok(text) to anon, authenticated;
grant execute on function public.calendario_guardar_colaborador(text, text, jsonb) to anon, authenticated;
grant execute on function public.calendario_borrar_colaborador(text, text) to anon, authenticated;
grant execute on function public.calendario_guardar_config(text, jsonb) to anon, authenticated;

-- Actualización en vivo para quienes tengan la página abierta
do $$
begin
  alter publication supabase_realtime add table public.calendario_colaboradores;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.calendario_config;
exception when duplicate_object then null;
end $$;

-- Configuración inicial
insert into public.calendario_config (id, data)
values ('main', '{"seats": 7, "start": "2026-10-01", "end": "2027-10-02", "holidays": []}')
on conflict (id) do nothing;

-- CLAVE DE EDICIÓN: córrelo tú en el SQL Editor de Supabase, cambiando el texto.
-- (Puedes volver a correrlo cuando quieras cambiar la clave.)
-- insert into privado.calendario_clave (id, hash)
-- values (1, extensions.crypt('ESCRIBE_AQUI_TU_CLAVE', extensions.gen_salt('bf')))
-- on conflict (id) do update set hash = excluded.hash;
