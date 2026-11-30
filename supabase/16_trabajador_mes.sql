-- ============================================================
-- RABBIT AI | Trabajador del mes anunciado
-- Pegar en Supabase > SQL Editor > New query > Run
-- Se puede correr dos veces: no duplica nada
-- ============================================================
create table if not exists public.trabajador_mes (
  mes text primary key check (mes ~ '^\d{4}-\d{2}$'),
  perfil uuid references public.perfiles(id) on delete set null,
  nombre text not null,
  total numeric not null default 0,
  anunciado_at timestamptz not null default now(),
  anunciado_por uuid references public.perfiles(id) on delete set null
);
alter table public.trabajador_mes enable row level security;

drop policy if exists tm_ver on public.trabajador_mes;
drop policy if exists tm_anunciar on public.trabajador_mes;
drop policy if exists tm_editar on public.trabajador_mes;
-- Todo el equipo puede ver quién ganó
create policy tm_ver on public.trabajador_mes for select to authenticated using (true);
-- Solo la Team Líder anuncia
create policy tm_anunciar on public.trabajador_mes for insert to authenticated with check (public.es_admin());
create policy tm_editar on public.trabajador_mes for update to authenticated using (public.es_admin()) with check (public.es_admin());
