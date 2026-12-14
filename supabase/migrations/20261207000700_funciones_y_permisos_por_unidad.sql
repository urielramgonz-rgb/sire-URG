alter table public.perfiles_sire
  add column funcion_operativa text
  check (funcion_operativa is null or (
    rol = 'campo' and funcion_operativa in ('bombero', 'maquinista')
  ));

alter table public.incidente_unidades
  add column observadores_ids uuid[] not null default '{}';

alter policy unidades_visibles on public.incidente_unidades using (
  exists (
    select from public.perfiles_sire p
    where p.usuario_id = (select auth.uid()) and p.activo
      and (p.rol = 'central' or (p.rol = 'campo' and (
        p.usuario_id in (jefe_id, maquinista_id)
        or p.usuario_id = any(observadores_ids)
      )))
  )
);

alter policy observaciones_de_personal_asignado on public.observaciones_incidente with check (
  autor_id = (select auth.uid()) and (
    exists (
      select from public.perfiles_sire p
      where p.usuario_id = (select auth.uid()) and p.activo and p.rol = 'central'
    ) or exists (
      select from public.incidente_unidades u
      where u.incidente_id = observaciones_incidente.incidente_id
        and u.maquinista_id = (select auth.uid())
    )
  )
);

create or replace function privado.vincular_personal_sire()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  nombre text := new.raw_app_meta_data ->> 'sire_usuario';
  rol_asignado text := new.raw_app_meta_data ->> 'sire_rol';
  funcion text := new.raw_app_meta_data ->> 'sire_funcion';
begin
  if nombre is null and rol_asignado is null then
    return new;
  end if;

  if nombre is null or nombre !~ '^[a-z0-9._-]{3,20}$'
    or rol_asignado is distinct from 'campo'
    or funcion is null or funcion not in ('bombero', 'maquinista')
    or new.email is distinct from
      'sire-' || encode(convert_to(nombre, 'UTF8'), 'hex') || '@cuentas.sire.example'
  then
    raise exception 'Identidad operativa de SIRE inválida';
  end if;

  insert into public.perfiles_sire (usuario_id, nombre_usuario, rol, funcion_operativa)
  values (new.id, nombre, rol_asignado, funcion);
  return new;
end;
$$;

create or replace function public.registrar_incidente(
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
    select from jsonb_to_recordset(p_unidades) as u(unidad text, jefe_id uuid, maquinista_id uuid, observadores_ids uuid[])
    where not exists (
      select from public.perfiles_sire where usuario_id = u.jefe_id and rol = 'campo' and activo
    ) or not exists (
      select from public.perfiles_sire where usuario_id = u.maquinista_id and rol = 'campo'
        and funcion_operativa = 'maquinista' and activo
    ) or exists (
      select from unnest(u.observadores_ids) as observador(id)
      where not exists (
        select from public.perfiles_sire p where p.usuario_id = observador.id and p.rol = 'campo' and p.activo
      )
    )
  ) then
    raise exception 'Asigna un maquinista habilitado y personal operativo activo';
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
  insert into public.incidente_unidades (incidente_id, unidad, jefe_id, maquinista_id, observadores_ids)
    select p_id, btrim(u.unidad), u.jefe_id, u.maquinista_id,
      coalesce(u.observadores_ids, array[]::uuid[])
    from jsonb_to_recordset(p_unidades) as u(unidad text, jefe_id uuid, maquinista_id uuid, observadores_ids uuid[]);
  return incidente;
end;
$$;

create or replace function public.registrar_marca_unidad(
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
      and operador = u.maquinista_id
      and p.rol = 'campo' and p.activo
    for update of u;
  if not found then
    raise exception 'Solo el maquinista asignado puede registrar las marcas' using errcode = '42501';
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

create or replace function public.guardar_informe_unidad(
  p_incidente_id uuid,
  p_unidad text,
  p_resultado text,
  p_resultado_prehospitalario text,
  p_motivo text,
  p_contenido jsonb,
  p_terminar boolean
) returns public.informes_unidad
language plpgsql security definer set search_path = ''
as $$
declare
  operador uuid := auth.uid();
  tripulacion public.incidente_unidades;
  informe public.informes_unidad;
begin
  select u.* into tripulacion
    from public.incidente_unidades u
    join public.perfiles_sire p on p.usuario_id = operador
    where u.incidente_id = p_incidente_id and u.unidad = p_unidad
      and operador = u.maquinista_id
      and p.rol = 'campo' and p.activo
    for update of u;
  if not found then
    raise exception 'Solo el maquinista asignado puede editar el informe' using errcode = '42501';
  end if;
  if p_terminar and tripulacion.jefe_id <> operador then
    raise exception 'Solo el jefe de servicio puede terminar el informe' using errcode = '42501';
  end if;

  insert into public.informes_unidad as i (
    incidente_id, unidad, resultado, resultado_prehospitalario, motivo, contenido,
    terminado_por, terminado_en
  ) values (
    p_incidente_id, p_unidad, p_resultado, p_resultado_prehospitalario,
    nullif(btrim(p_motivo), ''), p_contenido,
    case when p_terminar then operador end, case when p_terminar then now() end
  )
  on conflict (incidente_id, unidad) do update set
    resultado = excluded.resultado,
    resultado_prehospitalario = excluded.resultado_prehospitalario,
    motivo = excluded.motivo,
    contenido = excluded.contenido,
    terminado_por = excluded.terminado_por,
    terminado_en = excluded.terminado_en
  where i.validado_en is null
  returning * into informe;
  if not found then
    raise exception 'Central ya validó este informe';
  end if;
  return informe;
end;
$$;

-- El jefe puede cerrar un informe existente con sus datos intactos.
create function public.terminar_informe_unidad(p_incidente_id uuid, p_unidad text)
returns public.informes_unidad
language plpgsql security definer set search_path = ''
as $$
declare
  operador uuid := auth.uid();
  informe public.informes_unidad;
begin
  perform 1 from public.incidente_unidades u
    join public.perfiles_sire p on p.usuario_id = operador
    where u.incidente_id = p_incidente_id and u.unidad = p_unidad
      and u.jefe_id = operador and p.rol = 'campo' and p.activo
    for update of u;
  if not found then
    raise exception 'Solo el jefe de servicio puede terminar el informe' using errcode = '42501';
  end if;

  update public.informes_unidad
    set terminado_por = coalesce(terminado_por, operador), terminado_en = coalesce(terminado_en, now())
    where incidente_id = p_incidente_id and unidad = p_unidad and validado_en is null
    returning * into informe;
  if not found then
    raise exception 'Se requiere un informe guardado que Central aún no haya validado';
  end if;
  return informe;
end;
$$;

revoke all on function public.terminar_informe_unidad(uuid, text) from public, anon;
grant execute on function public.terminar_informe_unidad(uuid, text) to authenticated;
