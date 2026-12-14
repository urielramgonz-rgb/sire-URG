-- Se mantienen las políticas RLS de consulta de cada tabla.
do $$
declare tabla text;
begin
  foreach tabla in array array[
    'incidentes', 'incidente_unidades', 'marcas_unidad',
    'informes_unidad', 'cancelaciones_incidente', 'validaciones_cancelacion'
  ]
  loop
    if not exists (
      select from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public' and tablename = tabla
    ) then
      execute format('alter publication supabase_realtime add table public.%I', tabla);
    end if;
  end loop;
end;
$$;
