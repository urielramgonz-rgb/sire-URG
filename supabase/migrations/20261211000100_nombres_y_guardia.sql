alter table public.perfiles_sire
  add column nombre_completo text
  check (nombre_completo is null or length(btrim(nombre_completo)) between 1 and 160);

create or replace function privado.vincular_personal_sire()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  nombre text := new.raw_app_meta_data ->> 'sire_usuario';
  rol_asignado text := new.raw_app_meta_data ->> 'sire_rol';
  funcion text := new.raw_app_meta_data ->> 'sire_funcion';
  nombre_completo text := btrim(new.raw_app_meta_data ->> 'sire_nombre_completo');
begin
  if nombre is null and rol_asignado is null then
    return new;
  end if;
  if nombre is null or nombre !~ '^[a-z0-9._-]{3,20}$'
    or rol_asignado is distinct from 'campo'
    or funcion is null or funcion not in ('bombero', 'maquinista')
    or nombre_completo is null or length(nombre_completo) not between 1 and 160
    or new.email is distinct from
      'sire-' || encode(convert_to(nombre, 'UTF8'), 'hex') || '@cuentas.sire.example'
  then
    raise exception 'Identidad operativa de SIRE inválida';
  end if;
  insert into public.perfiles_sire
    (usuario_id, nombre_usuario, rol, funcion_operativa, nombre_completo)
  values (new.id, nombre, rol_asignado, funcion, nombre_completo);
  return new;
end;
$$;

create function public.personal_para_guardia()
returns table (
  usuario_id uuid, nombre_usuario text, rol text, activo boolean,
  funcion_operativa text, nombre_completo text
)
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (
    select from public.perfiles_sire p
    where p.usuario_id = auth.uid() and p.activo and p.rol = 'central'
  ) then
    raise exception 'Solo Central puede consultar la guardia' using errcode = '42501';
  end if;
  return query
    select p.usuario_id, p.nombre_usuario, p.rol, p.activo,
           p.funcion_operativa, p.nombre_completo
    from public.perfiles_sire p
    where p.rol = 'campo' and p.activo and p.funcion_operativa is not null
    order by p.nombre_completo, p.nombre_usuario;
end;
$$;
revoke all on function public.personal_para_guardia() from public, anon;
grant execute on function public.personal_para_guardia() to authenticated;

create function public.registrar_folio_c4(p_id uuid, p_folio text)
returns void
language plpgsql security definer set search_path = ''
as $$
begin
  if not exists (
    select from public.perfiles_sire p
    where p.usuario_id = auth.uid() and p.activo and p.rol = 'central'
  ) then
    raise exception 'Solo Central puede registrar el folio C4' using errcode = '42501';
  end if;
  if p_folio is null or length(btrim(p_folio)) = 0 then
    raise exception 'Escribe el folio C4';
  end if;
  update public.incidentes set folio_c4 = btrim(p_folio)
    where id = p_id and folio_c4 is null;
  if not found then
    raise exception 'El incidente no existe o ya tiene folio C4';
  end if;
end;
$$;
revoke all on function public.registrar_folio_c4(uuid, text) from public, anon;
grant execute on function public.registrar_folio_c4(uuid, text) to authenticated;
