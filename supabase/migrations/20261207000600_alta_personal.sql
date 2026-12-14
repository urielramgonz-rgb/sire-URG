alter table public.perfiles_sire
  add column nombre_usuario text unique
  check (nombre_usuario ~ '^[a-z0-9._-]{3,20}$');

-- Las cuentas operativas creadas desde SIRE quedan vinculadas en la misma
-- transacción que crea su identidad en Auth.
create function privado.vincular_personal_sire()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  nombre text := new.raw_app_meta_data ->> 'sire_usuario';
  rol_asignado text := new.raw_app_meta_data ->> 'sire_rol';
begin
  if nombre is null and rol_asignado is null then
    return new;
  end if;

  if nombre is null or nombre !~ '^[a-z0-9._-]{3,20}$'
    or rol_asignado is null or rol_asignado not in ('central', 'campo')
    or new.email is distinct from
      'sire-' || encode(convert_to(nombre, 'UTF8'), 'hex') || '@cuentas.sire.example'
  then
    raise exception 'Identidad operativa de SIRE inválida';
  end if;

  insert into public.perfiles_sire (usuario_id, nombre_usuario, rol)
  values (new.id, nombre, rol_asignado);
  return new;
end;
$$;

revoke all on function privado.vincular_personal_sire() from public, anon, authenticated;

create trigger vincular_personal_sire
after insert on auth.users
for each row execute function privado.vincular_personal_sire();
