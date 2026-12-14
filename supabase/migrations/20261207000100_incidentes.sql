create schema if not exists privado;

create table public.perfiles_sire (
  usuario_id uuid primary key references auth.users(id),
  rol text not null check (rol in ('central', 'campo', 'administrador')),
  activo boolean not null default true
);

create table privado.folios_mensuales (
  mes date primary key,
  ultimo integer not null check (ultimo between 1 and 999)
);

alter table privado.folios_mensuales enable row level security;
revoke all on schema privado from public, anon, authenticated;
revoke all on privado.folios_mensuales from public, anon, authenticated;

create table public.incidentes (
  id uuid primary key,
  creado_por uuid not null references public.perfiles_sire(usuario_id),
  registrado_en timestamptz not null,
  folio_sire text not null unique,
  folio_c4 text check (folio_c4 is null or length(btrim(folio_c4)) > 0),
  datos_emergencia jsonb not null check (jsonb_typeof(datos_emergencia) = 'object')
);

create table public.incidente_unidades (
  incidente_id uuid not null references public.incidentes(id),
  unidad text not null check (length(btrim(unidad)) > 0),
  jefe_id uuid not null references public.perfiles_sire(usuario_id),
  maquinista_id uuid not null references public.perfiles_sire(usuario_id),
  primary key (incidente_id, unidad)
);

alter table public.perfiles_sire enable row level security;
alter table public.incidentes enable row level security;
alter table public.incidente_unidades enable row level security;
revoke all on public.perfiles_sire, public.incidentes, public.incidente_unidades
  from anon, authenticated;
grant select on public.perfiles_sire, public.incidentes, public.incidente_unidades
  to authenticated;

create policy perfil_propio on public.perfiles_sire for select to authenticated
  using (usuario_id = (select auth.uid()));

create policy unidades_visibles on public.incidente_unidades for select to authenticated
  using (
    exists (
      select from public.perfiles_sire p
      where p.usuario_id = (select auth.uid()) and p.activo
        and (p.rol = 'central' or (p.rol = 'campo' and p.usuario_id in (jefe_id, maquinista_id)))
    )
  );

create policy incidentes_visibles on public.incidentes for select to authenticated
  using (
    exists (
      select from public.perfiles_sire p
      where p.usuario_id = (select auth.uid()) and p.activo and p.rol = 'central'
    ) or exists (select from public.incidente_unidades u where u.incidente_id = incidentes.id)
  );

-- El cliente conserva p_id al reintentar un alta.
create function public.registrar_incidente(
  p_id uuid,
  p_folio_c4 text,
  p_datos jsonb,
  p_unidades jsonb
) returns public.incidentes
language plpgsql security definer set search_path = ''
as $$
declare
  operador uuid := auth.uid();
  instante timestamptz := clock_timestamp();
  mes_local date := date_trunc('month', instante at time zone 'America/Mexico_City')::date;
  numero integer;
  incidente public.incidentes;
begin
  if not exists (
    select from public.perfiles_sire
    where usuario_id = operador and rol = 'central' and activo
  ) then
    raise exception 'Solo Central puede registrar incidentes' using errcode = '42501';
  end if;

  if p_id is null then
    raise exception 'Se requiere un identificador para el alta';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_id::text, 0));
  select * into incidente from public.incidentes where id = p_id;
  if found then
    if incidente.creado_por <> operador then
      raise exception 'Identificador de incidente en uso' using errcode = '42501';
    end if;
    return incidente;
  end if;

  if jsonb_typeof(p_unidades) is distinct from 'array' then
    raise exception 'Asigna al menos una unidad';
  end if;
  if jsonb_array_length(p_unidades) = 0 then
    raise exception 'Asigna al menos una unidad';
  end if;
  if exists (
    select from jsonb_to_recordset(p_unidades) as u(unidad text, jefe_id uuid, maquinista_id uuid)
    where not exists (
      select from public.perfiles_sire where usuario_id = u.jefe_id and rol = 'campo' and activo
    ) or not exists (
      select from public.perfiles_sire where usuario_id = u.maquinista_id and rol = 'campo' and activo
    )
  ) then
    raise exception 'La tripulación debe pertenecer a Campo y estar activa';
  end if;

  insert into privado.folios_mensuales as f (mes, ultimo) values (mes_local, 1)
  on conflict (mes) do update set ultimo = f.ultimo + 1
    where f.ultimo < 999
  returning ultimo into numero;
  if numero is null then
    raise exception 'Se agotó el consecutivo de tres cifras para este mes';
  end if;

  insert into public.incidentes (id, creado_por, registrado_en, folio_sire, folio_c4, datos_emergencia)
    values (p_id, operador, instante, to_char(mes_local, 'YYYY-MM') || '-' || lpad(numero::text, 3, '0'),
            nullif(btrim(p_folio_c4), ''), p_datos)
    returning * into incidente;
  insert into public.incidente_unidades (incidente_id, unidad, jefe_id, maquinista_id)
    select p_id, btrim(u.unidad), u.jefe_id, u.maquinista_id
    from jsonb_to_recordset(p_unidades) as u(unidad text, jefe_id uuid, maquinista_id uuid);
  return incidente;
end;
$$;

revoke all on function public.registrar_incidente(uuid, text, jsonb, jsonb) from public, anon;
grant execute on function public.registrar_incidente(uuid, text, jsonb, jsonb) to authenticated;
