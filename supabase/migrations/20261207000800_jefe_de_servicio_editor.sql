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
      and operador in (u.jefe_id, u.maquinista_id)
      and p.rol = 'campo' and p.activo
    for update of u;
  if not found then
    raise exception 'Solo el jefe de servicio o el maquinista asignado puede registrar los tiempos' using errcode = '42501';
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
      and operador in (u.jefe_id, u.maquinista_id)
      and p.rol = 'campo' and p.activo
    for update of u;
  if not found then
    raise exception 'Solo el jefe de servicio o el maquinista asignado puede editar el informe' using errcode = '42501';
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

alter policy observaciones_de_personal_asignado on public.observaciones_incidente with check (
  autor_id = (select auth.uid()) and (
    exists (
      select from public.perfiles_sire p
      where p.usuario_id = (select auth.uid()) and p.activo and p.rol = 'central'
    ) or exists (
      select from public.incidente_unidades u
      where u.incidente_id = observaciones_incidente.incidente_id
        and (select auth.uid()) in (u.jefe_id, u.maquinista_id)
    )
  )
);
