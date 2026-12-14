create table public.marcas_unidad (
  incidente_id uuid not null,
  unidad text not null,
  orden smallint not null check (orden between 1 and 4),
  ocurrio_en timestamptz not null,
  recibido_en timestamptz not null default now(),
  registrado_por uuid not null references public.perfiles_sire(usuario_id),
  primary key (incidente_id, unidad, orden),
  foreign key (incidente_id, unidad)
    references public.incidente_unidades(incidente_id, unidad)
);

alter table public.marcas_unidad enable row level security;
revoke all on public.marcas_unidad from anon, authenticated;
grant select on public.marcas_unidad to authenticated;

create policy marcas_visibles on public.marcas_unidad for select to authenticated
  using (exists (
    select from public.incidente_unidades u
    where u.incidente_id = marcas_unidad.incidente_id and u.unidad = marcas_unidad.unidad
  ));

-- Orden 1: salida; 2: escena; 3: disponible; 4: regreso.
create function public.registrar_marca_unidad(
  p_incidente_id uuid,
  p_unidad text,
  p_orden smallint,
  p_ocurrio_en timestamptz
) returns public.marcas_unidad
language plpgsql security definer set search_path = ''
as $$
declare
  operador uuid := auth.uid();
  marca public.marcas_unidad;
  minimo timestamptz;
begin
  if p_orden is null or p_orden not between 1 and 4 or p_ocurrio_en is null then
    raise exception 'Marca de tiempo inválida';
  end if;
  perform 1
    from public.incidente_unidades u
    join public.perfiles_sire p on p.usuario_id = operador
    where u.incidente_id = p_incidente_id and u.unidad = p_unidad
      and operador in (u.jefe_id, u.maquinista_id)
      and p.rol = 'campo' and p.activo
    for update of u;
  if not found then
    raise exception 'La unidad no está asignada a esta cuenta' using errcode = '42501';
  end if;

  select * into marca from public.marcas_unidad
    where incidente_id = p_incidente_id and unidad = p_unidad and orden = p_orden;
  if found then
    if marca.ocurrio_en = p_ocurrio_en then
      return marca;
    end if;
    raise exception 'Esta etapa ya tiene una marca registrada';
  end if;

  if p_orden = 1 then
    select registrado_en into minimo from public.incidentes where id = p_incidente_id;
  else
    select ocurrio_en into minimo from public.marcas_unidad
      where incidente_id = p_incidente_id and unidad = p_unidad and orden = p_orden - 1;
  end if;
  if minimo is null or p_ocurrio_en < minimo then
    raise exception 'Registra las etapas en orden cronológico';
  end if;

  insert into public.marcas_unidad (incidente_id, unidad, orden, ocurrio_en, registrado_por)
    values (p_incidente_id, p_unidad, p_orden, p_ocurrio_en, operador)
    returning * into marca;
  return marca;
end;
$$;

revoke all on function public.registrar_marca_unidad(uuid, text, smallint, timestamptz)
  from public, anon;
grant execute on function public.registrar_marca_unidad(uuid, text, smallint, timestamptz)
  to authenticated;

alter publication supabase_realtime add table public.marcas_unidad;
