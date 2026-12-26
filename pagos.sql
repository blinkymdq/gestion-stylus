-- =====================================================================
--  PAGOS POR CLIENTE - Grafica Stylus
--  Los pagos se cargan al cliente (la factura pasa a ser opcional)
--  Pegar en Supabase > SQL Editor > New query > Run
-- =====================================================================

-- 1. El pago ahora pertenece al cliente
alter table public.cobros add column if not exists cliente_id uuid references public.clientes(id) on delete restrict;
update public.cobros c set cliente_id = f.cliente_id from public.facturas f where f.id = c.factura_id and c.cliente_id is null;
alter table public.cobros alter column cliente_id set not null;
alter table public.cobros alter column factura_id drop not null;

-- 2. Opcional: a qué presupuesto corresponde
alter table public.cobros add column if not exists presupuesto_id uuid references public.presupuestos(id) on delete set null;

-- 3. Datos de cheque / e-cheque / transferencia
alter table public.cobros add column if not exists banco       text;
alter table public.cobros add column if not exists referencia  text;   -- N° de cheque u operación
alter table public.cobros add column if not exists fecha_cobro date;   -- fecha de pago del cheque

-- 4. Medios de pago (se suma e-cheque)
alter table public.cobros drop constraint if exists cobros_medio_check;
alter table public.cobros add constraint cobros_medio_check check (medio in
  ('efectivo','transferencia','echeque','cheque','mercado pago','tarjeta','otro'));

create index if not exists idx_cobros_cliente on public.cobros(cliente_id);
create index if not exists idx_cobros_presupuesto on public.cobros(presupuesto_id);

-- 5. Saldo de cada cliente: presupuestos aprobados - pagos
create or replace view public.v_saldos_clientes
with (security_invoker = true) as
select
  c.id,
  c.nombre,
  c.telefono,
  coalesce(p.total, 0)                        as aprobado,
  coalesce(k.total, 0)                        as pagado,
  coalesce(p.total, 0) - coalesce(k.total, 0) as saldo
from public.clientes c
left join (select cliente_id, sum(total) as total
             from public.presupuestos where estado = 'aprobado'
            group by cliente_id) p on p.cliente_id = c.id
left join (select cliente_id, sum(monto) as total
             from public.cobros
            group by cliente_id) k on k.cliente_id = c.id;

grant select on public.v_saldos_clientes to authenticated;
