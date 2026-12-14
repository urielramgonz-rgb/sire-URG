create table public.cancelaciones_incidente (
  incidente_id uuid primary key references public.incidentes(id),
  registrada_por uuid not null references public.perfiles_sire(usuario_id),
  registrada_en timestamptz not null default now(),
  motivo text
);

create table public.validaciones_cancelacion (
  incidente_id uuid not null references public.cancelaciones_incidente(incidente_id),
  unidad text not null,
  validada_por uuid not null references public.perfiles_sire(usuario_id),
  validada_en timestamptz not null default now(),
  motivo text,
  ubicacion_al_cancelar text,
  primary key (incidente_id, unidad),
  foreign key (incidente_id, unidad) references public.incidente_unidades(incidente_id, unidad)
);

alter table public.cancelaciones_incidente enable row level security;
alter table public.validaciones_cancelacion enable row level security;
revoke all on public.cancelaciones_incidente, public.validaciones_cancelacion from anon, authenticated;
grant select on public.cancelaciones_incidente, public.validaciones_cancelacion to authenticated;

create policy cancelaciones_visibles on public.cancelaciones_incidente for select to authenticated
  using (exists (
    select from public.incidentes i where i.id = cancelaciones_incidente.incidente_id
  ));

create policy validacion_cancelacion_visible on public.validaciones_cancelacion for select to authenticated
  using (exists (
    select from public.incidente_unidades u
    where u.incidente_id = validaciones_cancelacion.incidente_id and u.unidad = validaciones_cancelacion.unidad
  ));

create function public.registrar_cancelacion(p_incidente_id uuid, p_motivo text)
returns public.cancelaciones_incidente
language plpgsql security definer set search_path = ''
as $$
declare
  operador uuid := auth.uid();
  cancelacion public.cancelaciones_incidente;
begin
  if not exists (
    select from public.perfiles_sire where usuario_id = operador and rol = 'central' and activo
  ) then
    raise exception 'Solo Central puede registrar la cancelación' using errcode = '42501';
  end if;

  insert into public.cancelaciones_incidente (incidente_id, registrada_por, motivo)
    values (p_incidente_id, operador, nullif(btrim(p_motivo), ''))
    on conflict (incidente_id) do nothing
    returning * into cancelacion;
  if not found then
    select * into cancelacion from public.cancelaciones_incidente where incidente_id = p_incidente_id;
  end if;
  return cancelacion;
end;
$$;

create function public.validar_cancelacion_unidad(
  p_incidente_id uuid, p_unidad text, p_motivo text, p_ubicacion text
) returns public.validaciones_cancelacion
language plpgsql security definer set search_path = ''
as $$
declare
  operador uuid := auth.uid();
  validacion public.validaciones_cancelacion;
  ubicacion text := nullif(btrim(p_ubicacion), '');
begin
  perform 1 from public.incidente_unidades u
    join public.perfiles_sire p on p.usuario_id = operador
    where u.incidente_id = p_incidente_id and u.unidad = p_unidad
      and operador in (u.jefe_id, u.maquinista_id) and p.rol = 'campo' and p.activo
    for update of u;
  if not found then
    raise exception 'Solo el maquinista o el jefe asignado puede validar' using errcode = '42501';
  end if;

  if ubicacion is null and exists (
    select from public.marcas_unidad
    where incidente_id = p_incidente_id and unidad = p_unidad and orden = 1
  ) then
    raise exception 'Registra dónde estaba la unidad al recibir la cancelación';
  end if;

  insert into public.validaciones_cancelacion (incidente_id, unidad, validada_por, motivo, ubicacion_al_cancelar)
    values (p_incidente_id, p_unidad, operador, nullif(btrim(p_motivo), ''), ubicacion)
    on conflict (incidente_id, unidad) do nothing
    returning * into validacion;
  if not found then
    select * into validacion from public.validaciones_cancelacion
      where incidente_id = p_incidente_id and unidad = p_unidad;
  end if;
  return validacion;
end;
$$;

revoke all on function public.registrar_cancelacion(uuid, text) from public, anon;
revoke all on function public.validar_cancelacion_unidad(uuid, text, text, text) from public, anon;
grant execute on function public.registrar_cancelacion(uuid, text) to authenticated;
grant execute on function public.validar_cancelacion_unidad(uuid, text, text, text) to authenticated;

alter publication supabase_realtime add table public.cancelaciones_incidente;
