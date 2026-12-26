-- =====================================================================
--  FACTURACIÓN ELECTRÓNICA (ARCA / WSFEv1) - Grafica Stylus
--  Pegar en Supabase > SQL Editor > New query > Run
-- =====================================================================

-- 1. Datos fiscales de cada factura
alter table public.facturas add column if not exists ambiente          text default 'homo' check (ambiente in ('homo','prod','manual'));
alter table public.facturas add column if not exists punto_venta       integer;
alter table public.facturas add column if not exists cbte_tipo         integer default 11;     -- 11 = Factura C
alter table public.facturas add column if not exists cbte_nro          integer;
alter table public.facturas add column if not exists concepto          integer default 1;      -- 1 productos, 2 servicios, 3 ambos
alter table public.facturas add column if not exists doc_tipo          integer;                -- 80 CUIT, 96 DNI, 99 sin identificar
alter table public.facturas add column if not exists doc_nro           text;
alter table public.facturas add column if not exists cond_iva_receptor integer;                -- 1 RI, 4 Exento, 5 CF, 6 Monotributo
alter table public.facturas add column if not exists fch_serv_desde    date;
alter table public.facturas add column if not exists fch_serv_hasta    date;
alter table public.facturas add column if not exists fch_vto_pago      date;
alter table public.facturas add column if not exists cae               text;
alter table public.facturas add column if not exists cae_vto           date;
alter table public.facturas add column if not exists detalle           text;                   -- lo que se imprime en la factura
alter table public.facturas add column if not exists receptor_nombre   text;                   -- nombre/razón social al momento de facturar
alter table public.facturas add column if not exists receptor_domicilio text;
alter table public.facturas add column if not exists pdf_path          text;                   -- PDF adjunto en Storage
alter table public.facturas add column if not exists emitida_en        timestamptz;

-- el tipo de letra ya no es obligatorio (se guarda cbte_tipo)
alter table public.facturas alter column tipo drop not null;
alter table public.facturas alter column vencimiento drop not null;
alter table public.facturas alter column vencimiento drop default;

create unique index if not exists uq_facturas_comprobante
  on public.facturas (ambiente, punto_venta, cbte_tipo, cbte_nro)
  where cbte_nro is not null;

-- 2. Caché del token de ARCA (solo lo usa el servidor, nadie desde la página)
create table if not exists public.arca_token (
  ambiente   text primary key,
  token      text not null,
  sign       text not null,
  expira     timestamptz not null
);
alter table public.arca_token enable row level security;   -- sin políticas = inaccesible desde la página
revoke all on public.arca_token from anon, authenticated;

-- 3. Carpeta privada para los PDF adjuntos
insert into storage.buckets (id, name, public)
values ('facturas', 'facturas', false)
on conflict (id) do nothing;

drop policy if exists "facturas pdf logueado" on storage.objects;
create policy "facturas pdf logueado" on storage.objects
  for all to authenticated
  using (bucket_id = 'facturas')
  with check (bucket_id = 'facturas');

-- 4. Vista de facturas (se recrea para incluir las columnas nuevas)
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
