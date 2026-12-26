-- =====================================================================
--  RENGLONES DE FACTURA + LOCALIDAD/PROVINCIA - Grafica Stylus
--  Pegar en Supabase > SQL Editor > New query > Run
-- =====================================================================

-- Renglones de la factura: [{cantidad, descripcion, precio, bonif}]
alter table public.facturas add column if not exists items              jsonb;
alter table public.facturas add column if not exists receptor_localidad text;
alter table public.facturas add column if not exists receptor_provincia text;

-- Localidad y provincia del cliente
alter table public.clientes add column if not exists localidad text;
alter table public.clientes add column if not exists provincia text default 'Buenos Aires';

-- Se recrea la vista para que incluya las columnas nuevas
drop view if exists public.v_facturas;
create view public.v_facturas
with (security_invoker = true) as
select
  f.*,
  c.nombre as cliente_nombre,
  p.numero as presupuesto_numero,
  case when f.anulada then 'anulada'
       when f.cae is not null then 'autorizada'
       else 'registrada' end as estado
from public.facturas f
join public.clientes c on c.id = f.cliente_id
left join public.presupuestos p on p.id = f.presupuesto_id;

grant select on public.v_facturas to authenticated;
grant all on public.v_facturas to service_role;
