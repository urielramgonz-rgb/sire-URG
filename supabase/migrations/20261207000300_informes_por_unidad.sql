create table public.informes_unidad (
  incidente_id uuid not null,
  unidad text not null,
  resultado text not null check (resultado in ('atendido', 'falsa_alarma')),
  resultado_prehospitalario text check (resultado_prehospitalario = 'atencion_rechazada'),
  motivo text,
  contenido jsonb not null check (jsonb_typeof(contenido) = 'object'),
  terminado_por uuid references public.perfiles_sire(usuario_id),
  terminado_en timestamptz,
  validado_por uuid references public.perfiles_sire(usuario_id),
  validado_en timestamptz,
  primary key (incidente_id, unidad),
  foreign key (incidente_id, unidad) references public.incidente_unidades(incidente_id, unidad),
  check (resultado_prehospitalario is null or resultado = 'atendido'),
  check (
    (resultado <> 'falsa_alarma' and resultado_prehospitalario is null)
    or (motivo is not null and length(btrim(motivo)) > 0)
  )
);

alter table public.informes_unidad enable row level security;
revoke all on public.informes_unidad from anon, authenticated;
grant select on public.informes_unidad to authenticated;

create policy informe_visible on public.informes_unidad for select to authenticated using (
  exists (
    select from public.incidente_unidades u
    where u.incidente_id = informes_unidad.incidente_id and u.unidad = informes_unidad.unidad
  )
);

create function public.guardar_informe_unidad(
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
    raise exception 'La unidad no está asignada a esta cuenta' using errcode = '42501';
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

create function public.validar_informe_unidad(p_incidente_id uuid, p_unidad text)
returns public.informes_unidad
language plpgsql security definer set search_path = ''
as $$
declare
  operador uuid := auth.uid();
  informe public.informes_unidad;
begin
  if not exists (
    select from public.perfiles_sire where usuario_id = operador and rol = 'central' and activo
  ) then
    raise exception 'Solo Central puede validar el informe' using errcode = '42501';
  end if;

  update public.informes_unidad
    set validado_por = coalesce(validado_por, operador), validado_en = coalesce(validado_en, now())
    where incidente_id = p_incidente_id and unidad = p_unidad and terminado_en is not null
    returning * into informe;
  if not found then
    raise exception 'El jefe de servicio debe terminar el informe';
  end if;
  return informe;
end;
$$;

revoke all on function public.guardar_informe_unidad(uuid, text, text, text, text, jsonb, boolean)
  from public, anon;
revoke all on function public.validar_informe_unidad(uuid, text) from public, anon;
grant execute on function public.guardar_informe_unidad(uuid, text, text, text, text, jsonb, boolean)
  to authenticated;
grant execute on function public.validar_informe_unidad(uuid, text) to authenticated;
