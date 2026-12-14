create table public.observaciones_incidente (
  id uuid primary key,
  incidente_id uuid not null references public.incidentes(id),
  autor_id uuid not null default auth.uid() references public.perfiles_sire(usuario_id),
  creada_en timestamptz not null default now(),
  mensaje text not null check (length(btrim(mensaje)) > 0)
);

alter table public.observaciones_incidente enable row level security;
revoke all on public.observaciones_incidente from anon, authenticated;
grant select on public.observaciones_incidente to authenticated;
grant insert (id, incidente_id, mensaje) on public.observaciones_incidente to authenticated;

create policy observaciones_visibles on public.observaciones_incidente
  for select to authenticated using (
    exists (
      select from public.incidentes i where i.id = observaciones_incidente.incidente_id
    )
  );

create policy observaciones_de_personal_asignado on public.observaciones_incidente
  for insert to authenticated with check (
    autor_id = (select auth.uid()) and exists (
      select from public.incidentes i where i.id = observaciones_incidente.incidente_id
    )
  );

alter publication supabase_realtime add table public.observaciones_incidente;
