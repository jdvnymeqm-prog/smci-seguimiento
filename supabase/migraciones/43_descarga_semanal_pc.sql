-- Interruptor de la descarga semanal de Google Drive a la PC (Documentos\PLATAFORMA DE PROYECTOS).
-- El administrador lo cambia en Administración → Respaldos; el programa de la PC lo consulta antes de cada descarga.
insert into config (clave, valor) values ('descarga_semanal_pc', jsonb_build_object('activo', true, 'cambiado', now()))
on conflict (clave) do nothing;

-- Solo expone si está activa (sí/no): el programa de la PC no inicia sesión en la app.
create or replace function public.descarga_semanal_activa() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select (valor->>'activo')::boolean from config where clave = 'descarga_semanal_pc'), true);
$$;
revoke all on function public.descarga_semanal_activa() from public;
grant execute on function public.descarga_semanal_activa() to anon, authenticated;
