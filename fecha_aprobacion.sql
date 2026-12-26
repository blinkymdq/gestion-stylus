-- =====================================================================
--  FECHA DE APROBACIÓN DE PRESUPUESTOS - Grafica Stylus
--  Pegar en Supabase > SQL Editor > New query > Run
-- =====================================================================

-- 1. Nueva columna
alter table public.presupuestos add column if not exists aprobado_en date;

-- 2. A los ya aprobados se les pone la fecha del presupuesto (después se puede corregir)
update public.presupuestos set aprobado_en = fecha
where estado = 'aprobado' and aprobado_en is null;

-- 3. La función de aprobar ahora recibe la fecha de aprobación
drop function if exists public.aprobar_presupuesto(uuid, date);
create or replace function public.aprobar_presupuesto(
  p_id uuid,
  p_fecha_entrega date default null,
  p_fecha_aprobacion date default null
)
returns uuid
language plpgsql
set search_path = public
as $$
declare
  v_trabajo uuid;
  v_pres    public.presupuestos%rowtype;
begin
  select * into v_pres from public.presupuestos where id = p_id;
  if not found then
    raise exception 'Presupuesto no encontrado';
  end if;

  update public.presupuestos
     set estado = 'aprobado',
         aprobado_en = coalesce(p_fecha_aprobacion, current_date)
   where id = p_id;

  insert into public.trabajos (presupuesto_id, cliente_id, titulo, fecha_entrega)
  values (p_id, v_pres.cliente_id,
          coalesce(v_pres.titulo, 'Presupuesto #' || v_pres.numero),
          p_fecha_entrega)
  on conflict (presupuesto_id) do nothing
  returning id into v_trabajo;

  return v_trabajo;
end;
$$;

revoke execute on function public.aprobar_presupuesto(uuid, date, date) from public, anon;
grant  execute on function public.aprobar_presupuesto(uuid, date, date) to authenticated;

-- 4. Se recrea la vista para incluir la columna nueva
drop view if exists public.v_presupuestos;
create view public.v_presupuestos
with (security_invoker = true) as
select
  p.*,
  c.nombre as cliente_nombre,
  (p.estado = 'enviado' and p.valido_hasta < current_date) as sin_respuesta_vencido
from public.presupuestos p
join public.clientes c on c.id = p.cliente_id;

grant select on public.v_presupuestos to authenticated;
grant all on public.v_presupuestos to service_role;
