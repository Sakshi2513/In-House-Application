-- Godown stock: the item list, stock that arrives, and the quantity of each item.

-- the app does not ask for an item code, so the database gives one
create sequence item_code_seq start 1001;
alter table items alter column item_code set default 'IT-' || nextval('item_code_seq');
create unique index on items (lower(name), lower(coalesce(brand, '')));

grant usage on sequence item_code_seq to authenticated;
grant select, insert, update on items to authenticated;
create policy read_all on items for select to authenticated using (private.me() is not null);
create policy admin_add on items for insert to authenticated with check (private.my_role() = 'admin');
create policy admin_change on items for update to authenticated using (private.my_role() = 'admin');

-- everyone signed in sees the quantities; the movements behind them stay closed
create function stock_list() returns table (id uuid, name text, brand text, unit text, quantity numeric, reorder_level numeric)
language sql stable security definer set search_path = public as $$
  select i.id, i.name, i.brand, i.unit, coalesce(sum(m.quantity), 0), i.reorder_level
  from items i left join stock_movements m on m.item_id = i.id
  where i.is_active and private.me() is not null
  group by i.id order by i.name, i.brand
$$;

create function add_stock(p_item uuid, p_quantity numeric, p_rate numeric default null)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
begin
  if private.my_role() is distinct from 'admin' then perform fail('Only Admin adds stock'); end if;
  if p_quantity is null or p_quantity <= 0 then perform fail('Enter the quantity'); end if;
  if p_rate < 0 then perform fail('The price cannot be less than zero'); end if;
  if not exists (select 1 from items where id = p_item and is_active) then perform fail('This item is not in the list'); end if;
  insert into stock_movements(item_id, kind, quantity, rate, moved_by, moved_at) values (p_item, 'added', p_quantity, p_rate, auth.uid(), now());
end $$;

revoke execute on function stock_list, add_stock from public, anon;
grant execute on function stock_list, add_stock to authenticated;
