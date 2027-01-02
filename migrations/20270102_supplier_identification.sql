-- Supplier identification metadata is deliberately isolated from public products.
-- Existing products are assigned to Markaz because the current catalogue was imported from Markaz.
create table if not exists public.product_supplier_meta (
  product_id uuid primary key references public.products(id) on delete cascade,
  supplier_name text not null default 'Markaz' check (supplier_name in ('Markaz','YourMart')),
  supplier_code text not null unique,
  supplier_product_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.product_supplier_meta enable row level security;
drop policy if exists "Admins manage supplier metadata" on public.product_supplier_meta;
create policy "Admins manage supplier metadata" on public.product_supplier_meta
for all to authenticated
using (public.is_store_admin())
with check (public.is_store_admin());
grant select, insert, update, delete on public.product_supplier_meta to authenticated;

insert into public.product_supplier_meta(product_id,supplier_name,supplier_code)
select p.id,'Markaz','MZ-'||upper(substr(replace(p.id::text,'-',''),1,8))
from public.products p
on conflict (product_id) do nothing;

create or replace function public.place_store_order(
 p_customer_name text,p_phone text,p_address text,p_items jsonb,p_payment_method text
) returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
 v_order_id uuid; v_tracking_token uuid; v_subtotal numeric(12,2):=0; v_total numeric(12,2):=0;
 v_supplier_total numeric(12,2):=0; v_discount numeric(12,2):=0; v_extra numeric(12,2):=0;
 v_item jsonb; v_product_id uuid; v_product_name text; v_price numeric(12,2); v_cost numeric(12,2);
 v_quantity integer; v_size text; v_sizes text[]; v_saved_items jsonb:='[]'::jsonb;
 v_supplier_name text; v_supplier_code text; v_supplier_product_id text;
begin
 if length(trim(coalesce(p_customer_name,'')))=0 or length(trim(coalesce(p_phone,'')))=0 or length(trim(coalesce(p_address,'')))=0 then raise exception 'نام، فون اور پتہ ضروری ہیں۔'; end if;
 if p_payment_method not in ('Advance Transfer','Cash on Delivery') then raise exception 'ادائیگی کا طریقہ درست منتخب کریں۔'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 or jsonb_array_length(p_items)>50 then raise exception 'آرڈر میں درست سامان شامل کریں۔'; end if;
 for v_item in select value from jsonb_array_elements(p_items) loop
  v_product_id:=(v_item->>'product_id')::uuid; v_quantity:=(v_item->>'quantity')::integer; v_size:=nullif(trim(v_item->>'size'),'');
  if v_quantity<1 or v_quantity>99 then raise exception 'سامان کی مقدار درست نہیں۔'; end if;
  select p.name,p.price,p.cost_price,p.available_sizes into v_product_name,v_price,v_cost,v_sizes from public.products p where p.id=v_product_id and p.is_active=true;
  if not found then raise exception 'ایک یا زیادہ پروڈکٹس دستیاب نہیں۔'; end if;
  select m.supplier_name,m.supplier_code,m.supplier_product_id into v_supplier_name,v_supplier_code,v_supplier_product_id from public.product_supplier_meta m where m.product_id=v_product_id;
  if not found then v_supplier_name:='Unknown'; v_supplier_code:='UN-'||upper(substr(replace(v_product_id::text,'-',''),1,8)); v_supplier_product_id:=null; end if;
  if coalesce(array_length(v_sizes,1),0)>0 and (v_size is null or not (v_size=any(v_sizes))) then raise exception 'براہ کرم درست سائز منتخب کریں۔'; end if;
  if coalesce(array_length(v_sizes,1),0)=0 then v_size:=null; end if;
  v_subtotal:=v_subtotal+(v_price*v_quantity); v_supplier_total:=v_supplier_total+(coalesce(v_cost,0)*v_quantity);
  v_saved_items:=v_saved_items||jsonb_build_array(jsonb_build_object(
   'product_id',v_product_id,'name',v_product_name,'price',v_price,'quantity',v_quantity,'size',v_size,
   'supplier_name',v_supplier_name,'supplier_code',v_supplier_code,'supplier_product_id',v_supplier_product_id
  ));
 end loop;
 if p_payment_method='Advance Transfer' then v_discount:=round(v_subtotal*0.05,2); else v_extra:=100; end if;
 v_total:=v_subtotal-v_discount;
 insert into public.orders(customer_name,phone,address,items,total,status,payment_method,supplier_cost,delivery_fee,discount_amount)
 values(trim(p_customer_name),trim(p_phone),trim(p_address),v_saved_items,v_total,'new',p_payment_method,v_supplier_total,v_extra,v_discount)
 returning id,public_tracking_token into v_order_id,v_tracking_token;
 insert into public.order_items(order_id,product_id,product_name,quantity,price,selected_size)
 select v_order_id,(item->>'product_id')::uuid,item->>'name',(item->>'quantity')::integer,(item->>'price')::numeric,nullif(item->>'size','') from jsonb_array_elements(v_saved_items) as item;
 return v_tracking_token;
end;
$function$;
