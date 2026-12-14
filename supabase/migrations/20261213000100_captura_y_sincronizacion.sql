-- Captura durable e idempotente. La última escritura recibida prevalece.
begin;
alter table public.informes_unidad add column if not exists revision integer not null default 0;
alter table public.informes_unidad alter column resultado drop not null;

create table if not exists privado.operaciones_unidad (
  id uuid primary key,
  autor uuid not null,
  solicitud jsonb not null,
  respuesta jsonb not null,
  recibido_en timestamptz not null default now()
);
alter table privado.operaciones_unidad enable row level security;
revoke all on privado.operaciones_unidad from public, anon, authenticated;

create or replace function privado.comprobar_informe_completo()
returns trigger language plpgsql set search_path = '' as $$
begin
  if TG_OP = 'UPDATE' and old.validado_en is not null then
    if new is distinct from old then
      raise exception 'Central ya validó este informe. No admite modificaciones.';
    end if;
    return new;
  end if;
  if new.terminado_en is not null or new.validado_en is not null then
    if not exists (select 1 from public.marcas_unidad
      where incidente_id=new.incidente_id and unidad=new.unidad and orden=4) then
      raise exception 'Registra el regreso a Central antes de terminar el informe.';
    end if;
    if new.resultado is null or new.resultado not in ('atendido','falsa_alarma') then
      raise exception 'Selecciona el resultado del servicio.';
    end if;
    if nullif(btrim(new.contenido->>'eventos_campo'),'') is null
       or nullif(btrim(new.contenido->>'cierre_servicio'),'') is null then
      raise exception 'Completa las actividades realizadas y el cierre del servicio.';
    end if;
    if jsonb_typeof(new.contenido->'hubo_apoyo') is distinct from 'boolean' then
      raise exception 'Indica si hubo o no corporaciones de apoyo.';
    end if;
    if new.contenido->'hubo_apoyo' = 'true'::jsonb then
      if jsonb_typeof(new.contenido->'apoyos') is distinct from 'array' then
        raise exception 'Registra las corporaciones, unidades y personal de apoyo.';
      end if;
      if jsonb_array_length(new.contenido->'apoyos')=0 or exists (
        select 1 from jsonb_array_elements(new.contenido->'apoyos') a
        where nullif(btrim(a->>'corporacion'),'') is null
           or nullif(btrim(a->>'unidad'),'') is null
           or nullif(btrim(a->>'personal'),'') is null
      ) then
        raise exception 'Cada apoyo necesita corporación, unidad y personal.';
      end if;
    end if;
    if new.validado_en is not null and new.terminado_en is null then
      raise exception 'El jefe debe terminar el informe antes de validarlo.';
    end if;
  end if;
  new.revision := case when TG_OP='INSERT' then 1 else old.revision+1 end;
  return new;
end;
$$;
drop trigger if exists informe_completo on public.informes_unidad;
create trigger informe_completo before insert or update on public.informes_unidad
for each row execute function privado.comprobar_informe_completo();

create or replace function public.aplicar_operacion_unidad(
  p_operacion_id uuid, p_accion text, p_incidente_id uuid, p_unidad text, p_datos jsonb
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  operador uuid := auth.uid();
  asignacion public.incidente_unidades;
  perfil public.perfiles_sire;
  anterior privado.operaciones_unidad;
  solicitud jsonb := jsonb_build_object('accion',p_accion,'incidente',p_incidente_id,'unidad',p_unidad,'datos',p_datos);
  informe public.informes_unidad;
  respuesta jsonb;
begin
  if p_operacion_id is null or p_accion is null or p_accion not in ('guardar','terminar','validar')
     or p_datos is null or jsonb_typeof(p_datos)<>'object' then
    raise exception 'Operación inválida';
  end if;
  select * into perfil from public.perfiles_sire where usuario_id=operador and activo;
  if not found then raise exception 'Cuenta inactiva' using errcode='42501'; end if;
  select * into asignacion from public.incidente_unidades
    where incidente_id=p_incidente_id and unidad=p_unidad for update;
  if not found then raise exception 'Unidad no disponible'; end if;
  if p_accion='validar' then
    if perfil.rol<>'central' then raise exception 'Solo Central puede validar' using errcode='42501'; end if;
  elsif perfil.rol<>'campo' or operador not in (asignacion.jefe_id,asignacion.maquinista_id) then
    raise exception 'Solo el jefe o maquinista asignado puede editar' using errcode='42501';
  end if;
  if p_accion='terminar' and operador<>asignacion.jefe_id then
    raise exception 'Solo el jefe de servicio puede terminar el informe' using errcode='42501';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_operacion_id::text,0));
  select * into anterior from privado.operaciones_unidad where id=p_operacion_id;
  if found then
    if anterior.autor<>operador or anterior.solicitud<>solicitud then
      raise exception 'El identificador ya pertenece a otro envío';
    end if;
    return anterior.respuesta;
  end if;
  if p_accion='validar' then
    select * into informe from public.informes_unidad
      where incidente_id=p_incidente_id and unidad=p_unidad for update;
    if not found or informe.revision is distinct from (p_datos->>'revision')::integer then
      raise exception 'El informe cambió. Actualiza y revisa la última versión antes de validar.';
    end if;
    select * into informe from public.validar_informe_unidad(p_incidente_id,p_unidad);
  else
    select * into informe from public.guardar_informe_unidad(
      p_incidente_id,p_unidad,p_datos->>'resultado',p_datos->>'resultado_prehospitalario',
      p_datos->>'motivo',p_datos->'contenido',p_accion='terminar');
  end if;
  respuesta := to_jsonb(informe);
  insert into privado.operaciones_unidad(id,autor,solicitud,respuesta)
    values(p_operacion_id,operador,solicitud,respuesta);
  return respuesta;
end;
$$;
revoke all on function public.aplicar_operacion_unidad(uuid,text,uuid,text,jsonb) from public, anon;
grant execute on function public.aplicar_operacion_unidad(uuid,text,uuid,text,jsonb) to authenticated;
commit;
