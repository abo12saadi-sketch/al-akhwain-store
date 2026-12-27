-- Run once in Supabase SQL Editor
create table public.admins(id uuid primary key references auth.users(id));
create table public.catalog(id uuid primary key default gen_random_uuid(), kind text not null check(kind in ('category','brand','model','product','shipping')), name text not null, data jsonb not null default '{}');
create table public.orders(id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id), customer jsonb not null, items jsonb not null, total numeric not null, status text not null default 'جديد', created_at timestamptz default now());
alter table public.admins enable row level security;
alter table public.catalog enable row level security;
alter table public.orders enable row level security;
create function public.is_admin() returns boolean language sql security definer stable set search_path=public as $$select exists(select 1 from public.admins where id=auth.uid())$$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated;
create policy catalog_read on public.catalog for select using(true);
create policy catalog_write on public.catalog for all to authenticated using(public.is_admin()) with check(public.is_admin());
create policy order_read on public.orders for select to authenticated using(user_id=auth.uid() or public.is_admin());
create policy order_update on public.orders for update to authenticated using(public.is_admin()) with check(public.is_admin());
grant select on public.catalog to anon,authenticated;
grant insert,update,delete on public.catalog to authenticated;
grant select,update on public.orders to authenticated;
create function public.place_order(customer jsonb, cart jsonb) returns uuid language plpgsql security definer set search_path=public as $$
declare x jsonb; p record; n integer; total numeric:=0; items jsonb:='[]'; oid uuid; ship numeric:=0;
begin
if auth.uid() is null then raise exception 'Login required'; end if;
if coalesce(customer->>'name','')='' or coalesce(customer->>'phone','')='' or coalesce(customer->>'address','')='' or coalesce(customer->>'province','')='' then raise exception 'Missing customer details'; end if;
if jsonb_typeof(cart) is distinct from 'array' or jsonb_array_length(cart) not between 1 and 100 then raise exception 'Invalid cart'; end if;
for x in select * from jsonb_array_elements(cart) loop
n:=(x->>'qty')::integer; if n is null or n<1 or n>99 then raise exception 'Invalid quantity'; end if;
select * into p from public.catalog where id=(x->>'id')::uuid and kind='product' and coalesce((data->>'active')::boolean,true);
if not found then raise exception 'Product unavailable'; end if;
if coalesce((p.data->>'price')::numeric,-1)<0 then raise exception 'Invalid price'; end if;
total:=total+(p.data->>'price')::numeric*n;
items:=items||jsonb_build_array(jsonb_build_object('id',p.id,'name',p.name,'qty',n,'price',p.data->'price','color',x->>'color'));
end loop;
select coalesce((data->>'price')::numeric,0) into ship from public.catalog where kind='shipping' and name=customer->>'province' limit 1;
if ship is null then raise exception 'Shipping not configured'; end if;
insert into public.orders(user_id,customer,items,total) values(auth.uid(),customer,items,total+ship) returning id into oid; return oid;
end $$;
revoke all on function public.place_order(jsonb,jsonb) from public;
grant execute on function public.place_order(jsonb,jsonb) to authenticated;
-- Storage: public product images, admin writes only
insert into storage.buckets(id,name,public) values('product-images','product-images',true);
create policy image_read on storage.objects for select using(bucket_id='product-images');
create policy image_write on storage.objects for all to authenticated using(bucket_id='product-images' and public.is_admin()) with check(bucket_id='product-images' and public.is_admin());
