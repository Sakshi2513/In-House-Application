-- The app is for Pune only, so branches (migration 26) are removed.

alter table profiles drop column branch_id;
alter table jobs drop column branch_id;
alter table vehicles drop column branch_id;
alter table stock_movements drop column branch_id;
alter table invoices drop column branch_id;
alter table daily_summaries drop column branch_id;

-- dropping the column also drops the uniqueness that included it, so it is set again
alter table monthly_summaries drop column branch_id, add unique (month, head);
alter table stock_balances drop column branch_id, add unique (item_id);

drop function private.main_branch();
revoke usage on schema private from service_role;
drop table branches;
