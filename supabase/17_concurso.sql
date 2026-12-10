-- ============================================================
-- RABBIT AI | Concurso de proyectos 2026
-- Pegar en Supabase > SQL Editor > New query > Run (se puede correr dos veces)
-- Cada persona entra eligiendo su nombre y con una contraseña propia del concurso.
-- Las tablas no se pueden leer directamente: todo pasa por las funciones de abajo, que piden la contraseña.
-- Jurado: Mario y Manuel (usuarios "mario" y "manuel").
-- ============================================================
create table if not exists public.cc_config (
  id int primary key default 1 check (id = 1),
  cierre timestamptz not null default '2026-12-17 18:00:00-05',
  finalistas uuid[],
  ganadores uuid[],
  correo_finalistas timestamptz,
  correo_ganadores timestamptz
);
insert into public.cc_config (id) values (1) on conflict (id) do nothing;

create table if not exists public.cc_accesos (
  perfil uuid primary key references public.perfiles(id) on delete cascade,
  clave text not null,
  correo_at timestamptz,
  fallos int not null default 0,
  bloqueo timestamptz
);
create table if not exists public.cc_proyectos (
  perfil uuid primary key references public.perfiles(id) on delete cascade,
  datos jsonb not null default '{}',
  enviado boolean not null default false,
  enviado_at timestamptz,
  updated_at timestamptz not null default now()
);
create table if not exists public.cc_notas (
  proyecto uuid not null references public.cc_proyectos(perfil) on delete cascade,
  jurado uuid not null references public.perfiles(id) on delete cascade,
  n1 int check (n1 between 1 and 5),
  n2 int check (n2 between 1 and 5),
  n3 int check (n3 between 1 and 5),
  sus int check (sus between 1 and 5),
  primary key (proyecto, jurado)
);
alter table public.cc_config enable row level security;
alter table public.cc_accesos enable row level security;
alter table public.cc_proyectos enable row level security;
alter table public.cc_notas enable row level security;

-- ---------- Ayudas internas ----------
create or replace function public.cc_es_jurado(p uuid) returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from perfiles where id = p and activa and usuario in ('mario', 'manuel')) $$;

-- Contraseña tipo K7Q-29M (sin letras ni números que se confunden)
create or replace function public.cc_clave_nueva() returns text
language sql volatile set search_path = public as
$$ select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', 1 + get_byte(b, i) % 31, 1) || case when i = 2 then '-' else '' end, '' order by i)
   from (select uuid_send(gen_random_uuid()) b) x, generate_series(0, 5) i $$;

create or replace function public.cc_asegurar_accesos() returns void
language sql security definer set search_path = public as
$$ insert into cc_accesos (perfil, clave) select id, cc_clave_nueva() from perfiles where activa on conflict (perfil) do nothing $$;
select public.cc_asegurar_accesos();

create or replace function public.cc_fase() returns text
language sql stable security definer set search_path = public as
$$ select case when ganadores is not null then 'ganadores' when finalistas is not null then 'finalistas'
               when now() >= cierre then 'calificacion' else 'postulacion' end from cc_config where id = 1 $$;

-- Revisa la contraseña. Devuelve 'ok', 'clave' o 'bloqueo' (8 intentos fallidos = 5 minutos de espera)
create or replace function public.cc_auth(p_id uuid, p_clave text) returns text
language plpgsql security definer set search_path = public as $$
declare a cc_accesos; lim constant text := '[^A-Za-z0-9]';
begin
  select * into a from cc_accesos where perfil = p_id for update;
  if not found or not exists (select 1 from perfiles where id = p_id and activa) then return 'clave'; end if;
  if a.bloqueo is not null and a.bloqueo > now() then return 'bloqueo'; end if;
  if upper(regexp_replace(coalesce(p_clave, ''), lim, '', 'g')) = upper(regexp_replace(a.clave, lim, '', 'g')) then
    if a.fallos > 0 then update cc_accesos set fallos = 0, bloqueo = null where perfil = p_id; end if;
    return 'ok';
  end if;
  update cc_accesos set fallos = case when fallos >= 7 then 0 else fallos + 1 end,
                        bloqueo = case when fallos >= 7 then now() + interval '5 minutes' else null end where perfil = p_id;
  return 'clave';
end $$;

-- Puntos de un jurado sobre 85 (35 + 30 + 20)
create or replace function public.cc_pts(n1 int, n2 int, n3 int) returns numeric
language sql immutable as $$ select (n1 * 35 + n2 * 30 + n3 * 20) / 5.0 $$;

-- Lista de proyectos con su autor (uso interno)
create or replace function public.cc_ficha(p uuid) returns jsonb
language sql stable security definer set search_path = public as
$$ select jsonb_build_object('id', pr.perfil, 'tipo', pr.datos->>'tipo', 'proyecto', pr.datos->>'nombre', 'area', pr.datos->>'area',
     'nombre', pe.nombre, 'apellido', pe.apellido)
   from cc_proyectos pr join perfiles pe on pe.id = pr.perfil where pr.perfil = p $$;

create or replace function public.cc_fichas(ids uuid[]) returns jsonb
language sql stable security definer set search_path = public as
$$ select coalesce(jsonb_agg(cc_ficha(x) order by o), '[]') from unnest(coalesce(ids, '{}')) with ordinality t(x, o) $$;

-- ---------- Entrada ----------
create or replace function public.cc_personas() returns jsonb
language sql stable security definer set search_path = public as
$$ select coalesce(jsonb_agg(jsonb_build_object('id', id, 'nombre', nombre, 'apellido', apellido, 'jurado', cc_es_jurado(id)) order by nombre, apellido), '[]')
   from perfiles where activa $$;

create or replace function public.cc_entrar(p_id uuid, p_clave text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := cc_auth(p_id, p_clave);
begin
  if r <> 'ok' then return jsonb_build_object('error', r); end if;
  return (select jsonb_build_object('ok', true, 'id', id, 'nombre', nombre, 'apellido', apellido, 'area', area, 'cargo', cargo, 'jurado', cc_es_jurado(id))
          from perfiles where id = p_id);
end $$;

-- ---------- Participante ----------
create or replace function public.cc_estado(p_id uuid, p_clave text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := cc_auth(p_id, p_clave); c cc_config;
begin
  if r <> 'ok' then return jsonb_build_object('error', r); end if;
  select * into c from cc_config where id = 1;
  return jsonb_build_object('fase', cc_fase(), 'cierre', c.cierre,
    'proyecto', (select jsonb_build_object('datos', datos, 'enviado', enviado) from cc_proyectos where perfil = p_id),
    'finalistas', cc_fichas(c.finalistas), 'ganadores', cc_fichas(c.ganadores));
end $$;

-- Guarda el borrador (p_enviar = false) o envía / actualiza el proyecto (p_enviar = true)
create or replace function public.cc_guardar(p_id uuid, p_clave text, p_datos jsonb, p_enviar boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := cc_auth(p_id, p_clave); d jsonb; k text; ya boolean;
  claves constant text[] := array['nombre', 'area', 'tipo', 'problema', 'solucion', 'impacto', 'resultados', 'innovacion'];
begin
  if r <> 'ok' then return jsonb_build_object('error', r); end if;
  if cc_es_jurado(p_id) then return jsonb_build_object('error', 'jurado'); end if;
  if cc_fase() <> 'postulacion' then return jsonb_build_object('error', 'cerrado'); end if;
  d := '{}';
  foreach k in array claves loop d := d || jsonb_build_object(k, left(btrim(coalesce(p_datos->>k, '')), 6000)); end loop;
  select enviado into ya from cc_proyectos where perfil = p_id;
  if coalesce(ya, false) and not p_enviar then return jsonb_build_object('ok', true, 'enviado', true); end if;
  if p_enviar then
    foreach k in array claves loop if d->>k = '' then return jsonb_build_object('error', 'incompleto'); end if; end loop;
    if d->>'tipo' not in ('A', 'B') then return jsonb_build_object('error', 'incompleto'); end if;
  end if;
  insert into cc_proyectos (perfil, datos, enviado, enviado_at) values (p_id, d, p_enviar, case when p_enviar then now() end)
  on conflict (perfil) do update set datos = excluded.datos, updated_at = now(),
    enviado = cc_proyectos.enviado or excluded.enviado, enviado_at = coalesce(cc_proyectos.enviado_at, excluded.enviado_at);
  return jsonb_build_object('ok', true, 'enviado', p_enviar);
end $$;

-- ---------- Jurado ----------
create or replace function public.cc_jurado(p_id uuid, p_clave text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := cc_auth(p_id, p_clave); c cc_config;
begin
  if r <> 'ok' then return jsonb_build_object('error', r); end if;
  if not cc_es_jurado(p_id) then return jsonb_build_object('error', 'permiso'); end if;
  select * into c from cc_config where id = 1;
  return jsonb_build_object('fase', cc_fase(), 'cierre', c.cierre,
    'finalistas', coalesce(to_jsonb(c.finalistas), '[]'), 'ganadores', coalesce(to_jsonb(c.ganadores), '[]'),
    'correo_finalistas', c.correo_finalistas is not null, 'correo_ganadores', c.correo_ganadores is not null,
    'jurados', (select jsonb_agg(jsonb_build_object('id', id, 'nombre', nombre) order by nombre) from perfiles where cc_es_jurado(id)),
    'proyectos', (select coalesce(jsonb_agg(jsonb_build_object('id', pr.perfil, 'datos', pr.datos, 'nombre', pe.nombre, 'apellido', pe.apellido,
        'notas', (select coalesce(jsonb_object_agg(n.jurado, jsonb_build_object('n', jsonb_build_array(n.n1, n.n2, n.n3), 'sus', n.sus)), '{}')
                  from cc_notas n where n.proyecto = pr.perfil)) order by pr.enviado_at), '[]')
      from cc_proyectos pr join perfiles pe on pe.id = pr.perfil where pr.enviado));
end $$;

create or replace function public.cc_calificar(p_id uuid, p_clave text, p_proyecto uuid, p_n1 int, p_n2 int, p_n3 int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := cc_auth(p_id, p_clave);
begin
  if r <> 'ok' then return jsonb_build_object('error', r); end if;
  if not cc_es_jurado(p_id) then return jsonb_build_object('error', 'permiso'); end if;
  if cc_fase() <> 'calificacion' then return jsonb_build_object('error', 'fase'); end if;
  if not exists (select 1 from cc_proyectos where perfil = p_proyecto and enviado) then return jsonb_build_object('error', 'proyecto'); end if;
  insert into cc_notas (proyecto, jurado, n1, n2, n3) values (p_proyecto, p_id, p_n1, p_n2, p_n3)
  on conflict (proyecto, jurado) do update set n1 = excluded.n1, n2 = excluded.n2, n3 = excluded.n3;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.cc_sustentar(p_id uuid, p_clave text, p_proyecto uuid, p_sus int) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := cc_auth(p_id, p_clave);
begin
  if r <> 'ok' then return jsonb_build_object('error', r); end if;
  if not cc_es_jurado(p_id) then return jsonb_build_object('error', 'permiso'); end if;
  if cc_fase() <> 'finalistas' then return jsonb_build_object('error', 'fase'); end if;
  if not exists (select 1 from cc_config where id = 1 and p_proyecto = any (finalistas)) then return jsonb_build_object('error', 'proyecto'); end if;
  insert into cc_notas (proyecto, jurado, sus) values (p_proyecto, p_id, p_sus)
  on conflict (proyecto, jurado) do update set sus = excluded.sus;
  return jsonb_build_object('ok', true);
end $$;

-- Finalistas: los 2 mejores promedios de cada tipo. Solo cuando los dos jurados calificaron todo.
create or replace function public.cc_revelar_finalistas(p_id uuid, p_clave text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := cc_auth(p_id, p_clave); f uuid[]; nj int;
begin
  if r <> 'ok' then return jsonb_build_object('error', r); end if;
  if not cc_es_jurado(p_id) then return jsonb_build_object('error', 'permiso'); end if;
  perform 1 from cc_config where id = 1 for update;
  if cc_fase() <> 'calificacion' then return jsonb_build_object('error', 'fase'); end if;
  select count(*) into nj from perfiles where cc_es_jurado(id);
  if not exists (select 1 from cc_proyectos where enviado) or exists (
    select 1 from cc_proyectos pr where pr.enviado
      and (select count(*) from cc_notas n where n.proyecto = pr.perfil and n.n1 is not null and n.n2 is not null and n.n3 is not null and cc_es_jurado(n.jurado)) < nj
  ) then return jsonb_build_object('error', 'faltan'); end if;
  select array_agg(perfil order by tipo, pos) into f from (
    select pr.perfil, pr.datos->>'tipo' tipo,
      row_number() over (partition by pr.datos->>'tipo' order by avg(cc_pts(n.n1, n.n2, n.n3)) desc, pr.enviado_at) pos
    from cc_proyectos pr join cc_notas n on n.proyecto = pr.perfil where pr.enviado group by pr.perfil) t where pos <= 2;
  update cc_config set finalistas = f where id = 1;
  return jsonb_build_object('ok', true);
end $$;

-- Ganadores: uno por tipo. Total = promedio (85) + sustentación (15). Si empatan, gana la mejor sustentación.
create or replace function public.cc_revelar_ganadores(p_id uuid, p_clave text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r text := cc_auth(p_id, p_clave); c cc_config; g uuid[];
begin
  if r <> 'ok' then return jsonb_build_object('error', r); end if;
  if not cc_es_jurado(p_id) then return jsonb_build_object('error', 'permiso'); end if;
  select * into c from cc_config where id = 1 for update;
  if cc_fase() <> 'finalistas' then return jsonb_build_object('error', 'fase'); end if;
  if exists (select 1 from unnest(c.finalistas) x where not exists (select 1 from cc_notas n where n.proyecto = x and n.jurado = p_id and n.sus is not null))
  then return jsonb_build_object('error', 'faltan'); end if;
  select array_agg(perfil order by tipo) into g from (
    select pr.perfil, pr.datos->>'tipo' tipo,
      row_number() over (partition by pr.datos->>'tipo'
        order by avg(cc_pts(n.n1, n.n2, n.n3)) + coalesce(avg(n.sus), 0) * 3 desc, coalesce(avg(n.sus), 0) desc, avg(cc_pts(n.n1, n.n2, n.n3)) desc, pr.enviado_at) pos
    from cc_proyectos pr join cc_notas n on n.proyecto = pr.perfil where pr.perfil = any (c.finalistas) group by pr.perfil) t where pos = 1;
  update cc_config set ganadores = g where id = 1;
  return jsonb_build_object('ok', true);
end $$;

-- ---------- Panel de Marketing: lista de contraseñas ----------
create or replace function public.cc_accesos_lista() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not public.es_admin() then raise exception 'Sin permiso'; end if;
  perform cc_asegurar_accesos();
  return (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'nombre', p.nombre, 'apellido', p.apellido, 'area', p.area,
      'clave', a.clave, 'correo_enviado', a.correo_at is not null, 'jurado', cc_es_jurado(p.id)) order by p.nombre, p.apellido), '[]')
    from perfiles p join cc_accesos a on a.perfil = p.id where p.activa);
end $$;

-- Permisos: las funciones internas no se pueden llamar desde fuera
revoke all on function public.cc_es_jurado(uuid), public.cc_clave_nueva(), public.cc_asegurar_accesos(), public.cc_fase(), public.cc_auth(uuid, text),
  public.cc_ficha(uuid), public.cc_fichas(uuid[]), public.cc_accesos_lista() from public, anon, authenticated;
grant execute on function public.cc_personas(), public.cc_entrar(uuid, text), public.cc_estado(uuid, text), public.cc_guardar(uuid, text, jsonb, boolean),
  public.cc_jurado(uuid, text), public.cc_calificar(uuid, text, uuid, int, int, int), public.cc_sustentar(uuid, text, uuid, int),
  public.cc_revelar_finalistas(uuid, text), public.cc_revelar_ganadores(uuid, text) to anon, authenticated;
grant execute on function public.cc_accesos_lista() to authenticated;
-- La función de correos (concurso-correo) usa estas tres
grant execute on function public.cc_auth(uuid, text), public.cc_es_jurado(uuid), public.cc_fichas(uuid[]) to service_role;
grant select, update on public.cc_config, public.cc_accesos to service_role;
notify pgrst, 'reload schema';
