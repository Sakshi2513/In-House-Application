-- Things bought on site, with the bill, and their confirmation.

grant select on purchases, approvals to authenticated;

create policy read_purchases on purchases for select to authenticated
  using (user_id = private.me() or private.my_role() in ('admin', 'accounts') or private.in_my_team(user_id)
    or exists (select 1 from site_visits v join jobs j on j.id = v.job_id where v.id = site_visit_id and private.acts_as(j.supervisor_id)));
-- decisions on purchases only, for whoever can see the purchase
create policy read_purchase_decisions on approvals for select to authenticated
  using (exists (select 1 from purchases p where p.id = purchase_id));

create function add_purchase(p_visit uuid, p_item text, p_quantity numeric, p_unit text, p_shop text, p_bill_number text,
  p_amount numeric, p_paid_from paid_from, p_no_bill_reason text, p_photo jsonb default null)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare v_number text := nullif(trim(p_bill_number), '');
declare v_reason text := case when p_photo is null then nullif(trim(p_no_bill_reason), '') end;
begin
  perform private.check_open_visit(p_visit);
  if coalesce(trim(p_item), '') = '' or coalesce(trim(p_shop), '') = '' then perform fail('Write what was bought and the shop'); end if;
  if p_quantity is null or p_quantity <= 0 then perform fail('Enter the quantity'); end if;
  if p_amount is null or p_amount <= 0 then perform fail('Enter the amount'); end if;
  if p_paid_from is null then perform fail('Choose who paid'); end if;
  if p_photo is null and v_reason is null then perform fail('Add the bill photo, or say why there is no bill'); end if;
  insert into purchases(site_visit_id, user_id, item_name, quantity, unit, shop_name, bill_number, amount, paid_from, no_bill_reason, bill_file_id, duplicate_of_id)
  values (p_visit, auth.uid(), trim(p_item), p_quantity, p_unit, trim(p_shop), v_number, p_amount, p_paid_from, v_reason,
    case when p_photo is not null then private.add_site_photo(p_photo) end,
    -- the same shop, bill number and amount sent before is marked for the person confirming
    (select id from purchases where lower(shop_name) = lower(trim(p_shop)) and lower(bill_number) = lower(v_number)
      and amount = p_amount and status <> 'sent_back' order by created_at limit 1));
end $$;

-- the supervisor confirms a worker's purchase, Admin anyone's; nobody their own
create function review_purchase(p_id uuid, p_approve boolean, p_amount numeric, p_reason text)
returns void language plpgsql security definer set search_path = public set timezone = 'Asia/Kolkata' as $$
declare u purchases;
declare v_amount numeric;
begin
  select * into u from purchases where id = p_id and status = 'pending' for update;
  if u.id is null or not coalesce(private.may_review(u.user_id), false) then perform fail('You cannot decide on this purchase'); end if;
  if not p_approve and coalesce(trim(p_reason), '') = '' then perform fail('Give a reason for sending it back'); end if;
  if p_approve then v_amount := coalesce(p_amount, u.amount); end if;
  if v_amount <= 0 or v_amount > u.amount then perform fail('The approved amount cannot be more than the bill'); end if;
  update purchases set status = case when p_approve then 'approved' else 'sent_back' end::review_status, approved_amount = v_amount where id = p_id;
  insert into approvals(purchase_id, step, decision, approved_amount, reason, decided_by)
  values (p_id, 'purchase', case when p_approve then 'approved' else 'sent_back' end::review_status, v_amount, nullif(trim(p_reason), ''), auth.uid());
end $$;

revoke execute on function add_purchase, review_purchase from public, anon;
grant execute on function add_purchase, review_purchase to authenticated;
