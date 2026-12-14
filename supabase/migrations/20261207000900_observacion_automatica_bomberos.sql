-- El acceso de lectura de Bombero depende de su función activa.
alter policy unidades_visibles on public.incidente_unidades using (
  exists (
    select from public.perfiles_sire p
    where p.usuario_id = (select auth.uid()) and p.activo
      and (p.rol = 'central' or (p.rol = 'campo' and (
        p.funcion_operativa = 'bombero'
        or p.usuario_id in (jefe_id, maquinista_id)
      )))
  )
);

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
    select from jsonb_to_recordset(p_unidades) as u(unidad text, jefe_id uuid, maquinista_id uuid)
    where not exists (
      select from public.perfiles_sire where usuario_id = u.jefe_id and rol = 'campo' and activo
    ) or not exists (
      select from public.perfiles_sire where usuario_id = u.maquinista_id and rol = 'campo'
        and funcion_operativa = 'maquinista' and activo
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
  insert into public.incidente_unidades (incidente_id, unidad, jefe_id, maquinista_id)
    select p_id, btrim(u.unidad), u.jefe_id, u.maquinista_id
    from jsonb_to_recordset(p_unidades) as u(unidad text, jefe_id uuid, maquinista_id uuid);
  return incidente;
end;
$$;
