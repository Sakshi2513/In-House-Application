-- Material taken from the godown for a job, and what came back or was damaged.

grant select on material_issues, material_returns to authenticated;

-- seen by whoever can see the visit
create policy read_issues on material_issues for select to authenticated
  using (exists (select 1 from site_visits v where v.id = site_visit_id));
create policy read_returns on material_returns for select to authenticated
  using (exists (select 1 from material_issues i where i.id = material_issue_id));

create function take_material(p_visit uuid, p_item uuid, p_quantity numeric)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_have numeric;
declare v_issue uuid;
begin
  perform private.check_open_visit(p_visit);
  if p_quantity is null or p_quantity <= 0 then perform fail('Enter the quantity'); end if;
  -- the item is held until the end, so two people cannot take the same stock
  perform 1 from items where id = p_item and is_active for no key update;
  if not found then perform fail('Choose the item'); end if;
  select coalesce(sum(quantity), 0) into v_have from stock_movements where item_id = p_item;
  if p_quantity > v_have then perform fail(format('Only %s in the godown', trim_scale(v_have))); end if;
  insert into material_issues(site_visit_id, item_id, quantity, issued_by, issued_at)
  values (p_visit, p_item, p_quantity, auth.uid(), now()) returning id into v_issue;
  insert into stock_movements(item_id, kind, quantity, material_issue_id, moved_by, moved_at)
  values (p_item, 'issued', -p_quantity, v_issue, auth.uid(), now());
end $$;

-- returned and leftover material goes back into stock; damaged material stays used up
create function return_material(p_visit uuid, p_issue uuid, p_kind material_back, p_quantity numeric, p_reason text, p_photo jsonb default null)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_item uuid;
declare v_left numeric;
declare v_return uuid;
begin
  perform private.check_open_visit(p_visit);
  -- the caller's own material, taken for the job they are at
  select i.item_id, i.quantity into v_item, v_left
  from material_issues i
  join site_visits taken on taken.id = i.site_visit_id
  join site_visits here on here.id = p_visit and here.job_id = taken.job_id
  where i.id = p_issue and taken.user_id = auth.uid()
  for no key update of i;
  if v_item is null then perform fail('This material was not taken by you for this job'); end if;
  if p_kind is null then perform fail('Choose what happened'); end if;
  if p_quantity is null or p_quantity <= 0 then perform fail('Enter the quantity'); end if;
  v_left := v_left - coalesce((select sum(quantity) from material_returns where material_issue_id = p_issue), 0);
  if p_quantity > v_left then perform fail(format('Only %s is left from what you took', trim_scale(v_left))); end if;
  if p_kind = 'damaged' and coalesce(trim(p_reason), '') = '' then perform fail('Say how it was damaged'); end if;
  insert into material_returns(material_issue_id, kind, quantity, reason, photo_file_id)
  values (p_issue, p_kind, p_quantity, nullif(trim(p_reason), ''), case when p_photo is not null then private.add_site_photo(p_photo) end)
  returning id into v_return;
  if p_kind <> 'damaged' then
    insert into stock_movements(item_id, kind, quantity, material_return_id, moved_by, moved_at)
    values (v_item, 'returned', p_quantity, v_return, auth.uid(), now());
  end if;
end $$;

revoke execute on function take_material, return_material from public, anon;
grant execute on function take_material, return_material to authenticated;
