-- =====================================================================
--  HISTORIAL DE PRECIOS - Grafica Stylus
--  Junta en una lista todos los renglones de presupuestos y facturas
--  Pegar en Supabase > SQL Editor > New query > Run
-- =====================================================================

create or replace view public.v_historial_items
with (security_invoker = true) as
-- renglones de presupuestos
select
  'presupuesto'::text                        as origen,
  p.id                                       as doc_id,
  lpad(p.numero::text, 4, '0')               as doc_numero,
  p.estado                                   as estado,
  coalesce(p.aprobado_en, p.fecha)           as fecha,
  p.cliente_id,
  c.nombre                                   as cliente,
  p.titulo                                   as trabajo,
  i.descripcion,
  i.material,
  i.modo,
  i.ancho_m,
  i.alto_m,
  case when i.modo = 'm2' then round(coalesce(i.ancho_m,0) * coalesce(i.alto_m,0) * i.cantidad, 2) end as m2_total,
  i.cantidad,
  i.precio_unitario                          as precio,
  p.descuento_pct                            as bonif,
  i.subtotal                                 as importe
from public.presupuesto_items i
join public.presupuestos p on p.id = i.presupuesto_id
join public.clientes c     on c.id = p.cliente_id

union all

-- renglones de facturas reales (no se incluyen las de prueba)
select
  'factura'::text,
  f.id,
  f.numero,
  case when f.anulada then 'anulada' else 'facturada' end,
  f.fecha,
  f.cliente_id,
  coalesce(f.receptor_nombre, c.nombre),
  null,
  it->>'descripcion',
  null,
  'unidad',
  null,
  null,
  null,
  (it->>'cantidad')::numeric,
  (it->>'precio')::numeric,
  coalesce((it->>'bonif')::numeric, 0),
  (it->>'importe')::numeric
from public.facturas f
join public.clientes c on c.id = f.cliente_id
cross join lateral jsonb_array_elements(coalesce(f.items, '[]'::jsonb)) it
where f.ambiente <> 'homo';

grant select on public.v_historial_items to authenticated;
grant all on public.v_historial_items to service_role;
