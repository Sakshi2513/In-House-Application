# two people acting at the same moment
export MSYS_NO_PATHCONV=1
q() { docker exec -i pune_schema_test psql -U postgres -d pune -At -q "$@"; }
# 40 invoice numbers asked for at once must all differ, with no gap
for i in $(seq 1 40); do q -c "select next_number('invoice','2026-27')" > n$i.txt & done; wait
echo "numbers: $(cat n*.txt | grep -c INV) given, $(cat n*.txt | sort -u | grep -c INV) different, from $(cat n*.txt | sort -t- -k2 -n | head -1) to $(cat n*.txt | sort -t- -k2 -n | tail -1)"; rm n*.txt
# 48 bags left: two issues of 30 at once, only one may pass
for i in 1 2; do q -c "begin; insert into stock_movements(item_id,kind,quantity,moved_by,moved_at) values ('00000000-0000-0000-0000-000000000400','issued',-30,'00000000-0000-0000-0000-000000000001','2027-01-05'); select pg_sleep(2); commit;" > r$i.txt 2>&1 & done; wait
cat r1.txt r2.txt | grep ERROR; echo "stock issues refused: $(grep -l ERROR r1.txt r2.txt | wc -l) of 2"; rm r*.txt
q -c "select 'stock left ' || quantity from v_stock_on_hand where item_id = '00000000-0000-0000-0000-000000000400'"
