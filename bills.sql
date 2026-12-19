-- =====================================================================
-- ระบบจ่ายเช็คและใบสำคัญจ่าย (รวมกับโปรเจกต์ Supabase ของเงินสดย่อย)
-- รันหลังจาก supabase.sql แล้ว · รันซ้ำได้ (ข้อมูลเดิมไม่หาย)
-- ตารางแยกจากเงินสดย่อย (ขึ้นต้น bp_) ใช้บัญชีผู้ใช้ชุดเดียวกัน
-- =====================================================================

-- รายการใบรับวางบิล (นำเข้าจาก Autoflight PLAYLST2) + ข้อมูลการจ่าย
-- ชื่อคอลัมน์ภาษาไทยตามหัวตารางในชีต BillPayments เดิม
create table if not exists bp_bills (
  "Id" bigserial primary key,
  "สถานะ" text not null default '1',
  "วันนัดจ่าย" text not null default '',
  "วันที่เอกสาร" text not null default '',
  "เลขที่อ้างอิง" text not null default '',
  "รหัสผู้จำหน่าย" text not null default '',
  "ชื่อผู้จำหน่าย" text not null default '',
  "ยอดเงิน" numeric(14,2) not null default 0,
  "หักณที่จ่าย" numeric(14,2),
  "ยอดจ่ายสุทธิ" numeric(14,2),
  "วิธีจ่าย" text not null default '',
  "เลขที่เช็ค" text not null default '',
  "ธนาคาร-สาขา" text not null default '',
  "วันที่ในเช็ค" text not null default '',
  "จำนวนเงินในเช็ค" numeric(14,2),
  "วันที่รับ" text not null default '',
  "ผู้รับ" text not null default '',
  "วางบิลรอบใหม่" text not null default '',
  "วันนัดจ่ายรอบใหม่" text not null default '',
  "หมายเหตุ" text not null default '',
  "เลขที่ใบเสร็จ" text not null default '',
  "เลขที่ใบสำคัญจ่าย" text not null default '',
  "บันทึกล่าสุด" text not null default '',
  "ผู้บันทึก" text not null default ''
);

-- เจ้าหนี้ / ผู้รับเงิน (เพิ่มเองได้ · ที่มาจากใบวางบิลจะเพิ่มให้อัตโนมัติ)
create table if not exists bp_vendors (
  "Id" bigserial primary key,
  code text not null default '',
  name text not null default '',
  payee text not null default '',
  "desc" text not null default '',
  acct text not null default '',
  "whtLabel" text not null default '',
  "taxId" text not null default '',
  address text not null default '',
  phone text not null default '',
  note text not null default '',
  source text not null default 'เพิ่มเอง',
  "updatedAt" text not null default ''
);

-- คอลัมน์เพิ่มจากรายชื่อผู้จำหน่าย Autoflight (SUPPGRP)
alter table bp_vendors add column if not exists grp text not null default '';
alter table bp_vendors add column if not exists branch text not null default '';
alter table bp_vendors add column if not exists email text not null default '';

-- ใบสำคัญจ่ายทั่วไป (ค่าน้ำ ค่าไฟ ค่าโทรศัพท์ ฯลฯ ที่จ่ายจากบัญชีบริษัท ไม่ได้มาจากใบวางบิล)
create table if not exists bp_vouchers (
  "Id" bigserial primary key,
  "No" text not null default '',
  "Date" text not null default '',
  "Payee" text not null default '',
  "VendorCode" text not null default '',
  "Category" text not null default '',
  "Lines" jsonb not null default '[]',
  "Method" text not null default '',
  "Bank" text not null default '',
  "ChkNo" text not null default '',
  "ChkDate" text not null default '',
  "Receipt" text not null default '',
  "Amount" numeric(14,2) not null default 0,
  "Wht" numeric(14,2) not null default 0,
  "Net" numeric(14,2) not null default 0,
  "Note" text not null default '',
  "Status" text not null default 'ใช้งาน',
  "CancelReason" text not null default '',
  "CreatedBy" text not null default '',
  "CreatedAt" text not null default '',
  "UpdatedBy" text not null default '',
  "UpdatedAt" text not null default ''
);

-- สิทธิ์: อ่านได้เฉพาะผู้ที่ล็อกอิน / เขียนผ่าน bp_api เท่านั้น
do $$
declare t text;
begin
  foreach t in array array['bp_bills','bp_vendors','bp_vouchers'] loop
    execute format('alter table %I enable row level security', t);
    execute format('revoke all on %I from anon, authenticated', t);
    execute format('grant select on %I to authenticated', t);
    execute format('drop policy if exists bp_read on %I', t);
    execute format('create policy bp_read on %I for select to authenticated using (true)', t);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- ตัวช่วย
-- ---------------------------------------------------------------------
-- วันที่เก็บเป็น yyyy-mm-dd (ค.ศ.) หรือว่าง
create or replace function bp_date(v text, label text) returns text language plpgsql as $$
declare s text := btrim(coalesce(v, ''));
begin
  if s = '' then return ''; end if;
  if s !~ '^\d{4}-\d{2}-\d{2}$' then perform pc_err(label || ' ไม่ถูกต้อง (' || s || ')'); end if;
  begin perform s::date; exception when others then perform pc_err(label || ' ไม่ถูกต้อง (' || s || ')'); end;
  return s;
end $$;

create or replace function bp_num(v text, label text) returns numeric language plpgsql as $$
declare s text := replace(btrim(coalesce(v, '')), ',', ''); n numeric;
begin
  if s = '' then return null; end if;
  begin n := round(s::numeric, 2); exception when others then perform pc_err(label || ' ต้องเป็นตัวเลข'); end;
  if abs(n) >= 1e12 then perform pc_err(label || ' มากเกินไป'); end if;
  return n;
end $$;

create or replace function bp_refkey(v text) returns text language sql immutable as $$
  select upper(regexp_replace(btrim(coalesce(v, '')), '\s+', ' ', 'g')) $$;

create or replace function bp_bill_key(ref text, amt numeric) returns text language sql immutable as $$
  select bp_refkey(ref) || '|' || round(coalesce(amt, 0) * 100)::bigint $$;

-- คอลัมน์ที่หน้าเว็บแก้ได้ (ตอนบันทึกจ่าย / ใบเสร็จ / เลขที่ใบสำคัญจ่าย)
create or replace function bp_cols(kind text) returns text[] language sql immutable as $$
  select case kind
    when 'text' then array['สถานะ','วิธีจ่าย','เลขที่เช็ค','ธนาคาร-สาขา','ผู้รับ','วางบิลรอบใหม่','หมายเหตุ','เลขที่ใบเสร็จ','เลขที่ใบสำคัญจ่าย']
    when 'date' then array['วันที่ในเช็ค','วันที่รับ','วันนัดจ่ายรอบใหม่']
    when 'num'  then array['หักณที่จ่าย','ยอดจ่ายสุทธิ','จำนวนเงินในเช็ค']
    when 'base_text' then array['สถานะ','เลขที่อ้างอิง','รหัสผู้จำหน่าย','ชื่อผู้จำหน่าย']
    when 'base_date' then array['วันนัดจ่าย','วันที่เอกสาร']
  end $$;

-- แปลงข้อมูลจากหน้าเว็บเป็นค่าที่เก็บได้ (เฉพาะคอลัมน์ในรายการ) — คืน jsonb สำหรับ jsonb_populate_record
create or replace function bp_patch(it jsonb, texts text[], dates text[], nums text[]) returns jsonb language plpgsql as $$
declare k text; out jsonb := '{}';
begin
  for k in select jsonb_object_keys(it) loop
    if k = any(texts) then out := out || jsonb_build_object(k, left(btrim(coalesce(it->>k, '')), 500));
    elsif k = any(dates) then out := out || jsonb_build_object(k, bp_date(it->>k, k));
    elsif k = any(nums) then out := out || jsonb_build_object(k, bp_num(it->>k, k));
    end if;
  end loop;
  return out;
end $$;

-- เพิ่มเจ้าหนี้จากใบวางบิลให้อัตโนมัติ (ถ้ายังไม่มี) · ชื่อตรงกับรายที่ตั้งเอง (ต่างแค่ "บริษัท"/ช่องว่าง) → ใส่รหัสให้รายนั้น ไม่เพิ่มซ้ำ
create or replace function bp_name_norm(n text) returns text language sql immutable as $$
  select lower(regexp_replace(regexp_replace(btrim(coalesce(n, '')), '^บริษัท\s*', ''), '\s+', '', 'g'))
$$;

create or replace function bp_auto_vendor(c text, n text, src text) returns void language plpgsql as $$
declare vid bigint;
begin
  c := btrim(coalesce(c, '')); n := btrim(coalesce(n, ''));
  if n = '' then return; end if;
  if c <> '' then
    if exists (select 1 from bp_vendors where code = c) then return; end if;
    select "Id" into vid from bp_vendors where code = '' and (name = n or bp_name_norm(name) = bp_name_norm(n) or (payee <> '' and bp_name_norm(payee) = bp_name_norm(n)))
      order by (name = n) desc, "Id" limit 1;
    if vid is not null then update bp_vendors set code = c where "Id" = vid; return; end if;
  elsif exists (select 1 from bp_vendors where name = n or bp_name_norm(name) = bp_name_norm(n)) then return;
  end if;
  insert into bp_vendors(code, name, source, "updatedAt") values (c, n, src, pc_now());
end $$;


-- เพิ่มใบวางบิล 1 รายการ (ข้ามถ้าซ้ำ: เลขที่อ้างอิง + ยอดเงินเดียวกัน) — full = ย้ายข้อมูลจากระบบเดิม (รับข้อมูลการจ่ายด้วย)
create or replace function bp_insert_bill(o jsonb, usr text, is_full boolean) returns boolean language plpgsql as $$
declare r bp_bills; t text[]; d text[]; n text[];
begin
  if coalesce(o->>'เลขที่อ้างอิง', '') = '' and coalesce(o->>'ใบรับวางบิล', '') <> '' then o := o || jsonb_build_object('เลขที่อ้างอิง', o->>'ใบรับวางบิล'); end if;
  if coalesce(o->>'วันที่เอกสาร', '') = '' and coalesce(o->>'วันที่', '') <> '' then o := o || jsonb_build_object('วันที่เอกสาร', o->>'วันที่'); end if;
  t := bp_cols('base_text'); d := bp_cols('base_date'); n := array['ยอดเงิน','หักณที่จ่าย','ยอดจ่ายสุทธิ'];
  if is_full then t := t || bp_cols('text'); d := d || bp_cols('date'); n := n || bp_cols('num'); end if;
  r := jsonb_populate_record(null::bp_bills, bp_patch(o, t, d, n));
  if coalesce(btrim(r."ชื่อผู้จำหน่าย"), '') = '' then return false; end if;
  if r."ยอดเงิน" is null then perform pc_err('ใบวางบิล ' || coalesce(r."เลขที่อ้างอิง", '') || ' ไม่มียอดเงิน'); end if;
  if exists (select 1 from bp_bills b where bp_bill_key(b."เลขที่อ้างอิง", b."ยอดเงิน") = bp_bill_key(r."เลขที่อ้างอิง", r."ยอดเงิน")) then return false; end if;
  r."Id" := nextval(pg_get_serial_sequence('bp_bills', 'Id'));
  r."สถานะ" := coalesce(nullif(r."สถานะ", ''), '1');
  r."บันทึกล่าสุด" := case when is_full then coalesce(nullif(left(btrim(coalesce(o->>'บันทึกล่าสุด', '')), 40), ''), pc_now()) else pc_now() end;
  r."ผู้บันทึก" := usr;
  -- คอลัมน์ข้อความที่ไม่ได้ส่งมา = ว่าง
  r := jsonb_populate_record(r, (select coalesce(jsonb_object_agg(k, ''), '{}') from unnest(bp_cols('text') || bp_cols('date') || bp_cols('base_text') || bp_cols('base_date')) k
                                 where to_jsonb(r)->>k is null));
  insert into bp_bills select r.*;
  perform bp_auto_vendor(r."รหัสผู้จำหน่าย", r."ชื่อผู้จำหน่าย", 'จากใบวางบิล');
  return true;
end $$;

-- ---------------------------------------------------------------------
-- คำสั่ง
-- ---------------------------------------------------------------------
-- บันทึกจ่าย / แก้ไข / ยกเลิกการจ่าย / ใส่เลขที่ใบเสร็จ (ได้หลายรายการพร้อมกัน)
create or replace function bp_pay(p jsonb, usr text) returns jsonb language plpgsql as $$
declare it jsonb; r bp_bills; errs text[] := '{}'; done int := 0; id bigint; chk jsonb;
begin
  for it in select * from jsonb_array_elements(coalesce(p->'items', '[]')) loop
    id := nullif(it->>'rowId', '')::bigint;
    select * into r from bp_bills where "Id" = id for update;
    if not found then errs := errs || ('ไม่พบรายการที่ ' || coalesce(it->>'rowId', '?') || ' (อาจถูกลบไปแล้ว) — กด "ดึงข้อมูลล่าสุด" แล้วทำใหม่'); continue; end if;
    chk := it->'_check';
    if chk is not null and bp_bill_key(r."เลขที่อ้างอิง", r."ยอดเงิน") <> bp_bill_key(chk->>'ref', bp_num(chk->>'amt', 'ยอดเงิน')) then
      errs := errs || ('รายการ ' || r."เลขที่อ้างอิง" || ' ข้อมูลไม่ตรงกับที่เปิดอยู่ — กด "ดึงข้อมูลล่าสุด" แล้วทำใหม่'); continue;
    end if;
    r := jsonb_populate_record(r, bp_patch(it, bp_cols('text'), bp_cols('date'), bp_cols('num')));
    r."บันทึกล่าสุด" := pc_now(); r."ผู้บันทึก" := usr;
    delete from bp_bills where "Id" = r."Id";
    insert into bp_bills select r.*;
    done := done + 1;
  end loop;
  if done > 0 then perform pc_audit(usr, 'bp:บันทึกจ่าย', 'bp_bills', '', jsonb_build_object('n', done, 'items', p->'items')); end if;
  return jsonb_build_object('success', cardinality(errs) = 0, 'updated', done, 'errors', to_jsonb(errs));
end $$;

-- นำเข้าใบรับวางบิล (PLAYLST2) — ผู้ดูแลระบบ
create or replace function bp_import(p jsonb, usr text, is_full boolean) returns jsonb language plpgsql as $$
declare o jsonb; added int := 0; total int := 0; v jsonb;
begin
  if not pc_is_admin() then perform pc_err('เฉพาะผู้ดูแลระบบเท่านั้นที่นำเข้าข้อมูลได้'); end if;
  for o in select * from jsonb_array_elements(coalesce(p->'rows', '[]')) loop
    total := total + 1;
    if bp_insert_bill(o, usr, is_full) then added := added + 1; end if;
  end loop;
  if is_full then
    for v in select * from jsonb_array_elements(coalesce(p->'vendors', '[]')) loop
      perform bp_vendor_save(jsonb_build_object('item', v || jsonb_build_object('source', 'ระบบเดิม')), usr, true);
    end loop;
  end if;
  perform pc_audit(usr, case when is_full then 'bp:ย้ายข้อมูลจากระบบเดิม' else 'bp:นำเข้าใบวางบิล' end, 'bp_bills', '', jsonb_build_object('added', added, 'skipped', total - added));
  return jsonb_build_object('success', true, 'added', added, 'skipped', total - added);
end $$;

-- เพิ่ม/แก้ไขเจ้าหนี้ (หาจาก Id → รหัส → ชื่อ) — ส่งมาเฉพาะช่องที่ต้องการแก้
create or replace function bp_vendor_save(p jsonb, usr text, quiet boolean default false) returns jsonb language plpgsql as $$
declare it jsonb := coalesce(p->'item', '{}'); v bp_vendors; c text; n text; id bigint; isnew boolean := false;
  cols text[] := array['code','name','payee','desc','acct','whtLabel','taxId','address','phone','note','source','grp','branch','email'];
begin
  c := btrim(coalesce(it->>'code', '')); n := btrim(coalesce(it->>'name', ''));
  id := nullif(it->>'Id', '')::bigint;
  if id is not null then
    select * into v from bp_vendors where "Id" = id;
    if not found then perform pc_err('ไม่พบเจ้าหนี้รายการนี้ (อาจถูกลบไปแล้ว)'); end if;
  else
    if c <> '' then select * into v from bp_vendors where code = c limit 1; end if;
    if v."Id" is null and n <> '' then select * into v from bp_vendors where name = n and (code = '' or c = '') limit 1; end if;
    if v."Id" is null then isnew := true; v := jsonb_populate_record(null::bp_vendors, '{}'); v."Id" := nextval(pg_get_serial_sequence('bp_vendors', 'Id'));
      v := jsonb_populate_record(v, (select jsonb_object_agg(k, '') from unnest(cols) k)); v.source := 'เพิ่มเอง'; end if;
  end if;
  v := jsonb_populate_record(v, (select coalesce(jsonb_object_agg(k, left(btrim(coalesce(it->>k, '')), case when k in ('address', 'note') then 500 else 200 end)), '{}')
                                 from jsonb_object_keys(it) k where k = any(cols)));
  if btrim(v.name) = '' then perform pc_err('กรุณาใส่ชื่อเจ้าหนี้ / ผู้รับเงิน'); end if;
  if v.code <> '' and exists (select 1 from bp_vendors where code = v.code and "Id" <> v."Id") then
    perform pc_err('รหัส ' || v.code || ' มีอยู่แล้ว (' || (select name from bp_vendors where code = v.code and "Id" <> v."Id" limit 1) || ')'); end if;
  v."updatedAt" := pc_now();
  delete from bp_vendors where "Id" = v."Id";
  insert into bp_vendors select v.*;
  if not quiet then perform pc_audit(usr, case when isnew then 'bp:เพิ่มเจ้าหนี้' else 'bp:แก้ไขเจ้าหนี้' end, 'bp_vendors', v."Id"::text, to_jsonb(v)); end if;
  return jsonb_build_object('success', true, 'id', v."Id");
end $$;

-- นำเข้ารายชื่อผู้จำหน่ายจาก Autoflight (SUPPGRP.CSV) — ผู้ดูแลระบบ
-- อัปเดตเฉพาะ ชื่อ ที่อยู่ โทร อีเมล สาขา กลุ่ม · ไม่แตะรายการจ่ายประจำ / ชื่อในใบ / หัก ณ ที่จ่าย / เลขผู้เสียภาษี ที่ตั้งไว้
create or replace function bp_vendor_import(p jsonb, usr text) returns jsonb language plpgsql as $$
declare it jsonb; c text; n text; k text; v bp_vendors; item jsonb; added int := 0; updated int := 0;
begin
  if not pc_is_admin() then perform pc_err('เฉพาะผู้ดูแลระบบเท่านั้นที่นำเข้าข้อมูลได้'); end if;
  for it in select * from jsonb_array_elements(coalesce(p->'items', '[]')) loop
    c := btrim(coalesce(it->>'code', '')); n := btrim(coalesce(it->>'name', ''));
    if c = '' or n = '' then continue; end if;
    v := null;
    select * into v from bp_vendors where code = c limit 1;
    if v."Id" is null then select * into v from bp_vendors where code = '' and name = n limit 1; end if;
    item := jsonb_build_object('code', c, 'name', n);
    -- ข้อมูลติดต่อ: ใช้ของ Autoflight แทนของเดิม (เฉพาะช่องที่ไฟล์นั้นมี)
    foreach k in array array['address', 'phone', 'email', 'branch', 'grp'] loop
      if it ? k then item := item || jsonb_build_object(k, coalesce(it->>k, '')); end if;
    end loop;
    -- เลขผู้เสียภาษี / ชื่อในใบสำคัญจ่าย: เติมให้เฉพาะช่องที่ยังว่าง
    foreach k in array array['taxId', 'payee'] loop
      if coalesce(it->>k, '') <> '' and (v."Id" is null or coalesce(to_jsonb(v)->>k, '') = '') then
        item := item || jsonb_build_object(k, it->>k); end if;
    end loop;
    if v."Id" is null then item := item || jsonb_build_object('source', 'Autoflight'); added := added + 1;
    else item := item || jsonb_build_object('Id', v."Id"); updated := updated + 1; end if;
    perform bp_vendor_save(jsonb_build_object('item', item), usr, true);
  end loop;
  perform pc_audit(usr, 'bp:นำเข้าผู้จำหน่ายจาก Autoflight', 'bp_vendors', '', jsonb_build_object('added', added, 'updated', updated));
  return jsonb_build_object('success', true, 'added', added, 'updated', updated);
end $$;

-- คำนวณยอดจากบรรทัดบัญชีของใบสำคัญจ่าย: Net = Cr. บรรทัดเช็ค/เงินสด/โอน · Wht = Cr. บรรทัดหัก ณ ที่จ่าย
create or replace function bp_lines(lines jsonb) returns jsonb language plpgsql as $$
declare l jsonb; out jsonb := '[]'; t text; a text; dr numeric; cr numeric; sdr numeric := 0; scr numeric := 0; pay numeric := 0; npay int := 0; wht numeric := 0;
begin
  if jsonb_typeof(coalesce(lines, '[]')) <> 'array' then perform pc_err('รายการไม่ถูกต้อง'); end if;
  if jsonb_array_length(lines) > 8 then perform pc_err('รายการได้ไม่เกิน 8 บรรทัด'); end if;
  for l in select * from jsonb_array_elements(lines) loop
    t := left(btrim(coalesce(l->>'t', '')), 200); a := left(btrim(coalesce(l->>'a', '')), 30);
    dr := bp_num(l->>'dr', 'Dr.'); cr := bp_num(l->>'cr', 'Cr.');
    sdr := sdr + coalesce(dr, 0); scr := scr + coalesce(cr, 0);
    if cr is not null and t ~ '(เช็ค|เงินสด|โอน|หักบัญชี)' then pay := pay + cr; npay := npay + 1; end if;
    if cr is not null and t ~ 'หัก ?ณ ?ที่จ่าย' then wht := wht + cr; end if;
    out := out || jsonb_build_array(jsonb_build_object('t', t, 'a', a, 'dr', coalesce(to_jsonb(dr), '""'), 'cr', coalesce(to_jsonb(cr), '""')));
  end loop;
  return jsonb_build_object('lines', out, 'net', case when npay > 0 then pay else sdr - scr end, 'wht', wht, 'dr', sdr, 'cr', scr);
end $$;

-- เลขที่ใบสำคัญจ่าย ตามสมุดเงินสดจ่าย PC ของ Autoflight (ทุกวิธีจ่าย) + ปี พ.ศ. 2 หลัก + เดือน + ลำดับ
drop function if exists bp_next_no(text);
create or replace function bp_next_no(d text, method text default 'เช็ค') returns text language plpgsql as $$
declare dt date := coalesce(nullif(d, '')::date, pc_today()); pre text; mx int;
begin
  pre := 'PC' || right(((extract(year from dt))::int + 543)::text, 2) || to_char(dt, 'MM') || '-';
  select coalesce(max(nullif(substring(x from '^' || pre || '(\d+)$'), '')::int), 0) into mx from (
    select "No" x from bp_vouchers union all select "เลขที่ใบสำคัญจ่าย" from bp_bills) s;
  return pre || lpad((mx + 1)::text, 3, '0');
end $$;

create or replace function bp_gv_save(p jsonb, usr text) returns jsonb language plpgsql as $$
declare it jsonb := coalesce(p->'v', '{}'); v bp_vouchers; id bigint; calc jsonb; isnew boolean := false; m text;
begin
  id := nullif(it->>'Id', '')::bigint;
  if id is not null then
    select * into v from bp_vouchers where "Id" = id for update;
    if not found then perform pc_err('ไม่พบใบสำคัญจ่ายนี้ (อาจถูกลบไปแล้ว)'); end if;
    if v."Status" = 'ยกเลิก' then perform pc_err('ใบนี้ถูกยกเลิกแล้ว แก้ไขไม่ได้'); end if;
  else
    isnew := true; v := jsonb_populate_record(null::bp_vouchers, '{}');
    v."Id" := nextval(pg_get_serial_sequence('bp_vouchers', 'Id')); v."Status" := 'ใช้งาน'; v."CancelReason" := '';
    v."CreatedBy" := usr; v."CreatedAt" := pc_now();
  end if;
  v."Date" := bp_date(it->>'date', 'วันที่');
  if v."Date" = '' then perform pc_err('กรุณาใส่วันที่'); end if;
  v."Payee" := pc_req(it->>'payee', 'จ่ายให้', 200);
  v."VendorCode" := left(btrim(coalesce(it->>'vendorCode', '')), 50);
  v."Category" := left(btrim(coalesce(it->>'category', '')), 100);
  m := btrim(coalesce(it->>'method', ''));
  if m not in ('เช็ค', 'เงินสด', 'โอน', 'หักบัญชี') then perform pc_err('กรุณาเลือกวิธีจ่าย'); end if;
  v."Method" := m;
  v."Bank" := left(btrim(coalesce(it->>'bank', '')), 100);
  v."ChkNo" := left(btrim(coalesce(it->>'chk', '')), 50);
  v."ChkDate" := bp_date(it->>'chkDate', 'ลงวันที่');
  v."Receipt" := left(btrim(coalesce(it->>'receipt', '')), 100);
  v."Note" := left(btrim(coalesce(it->>'note', '')), 500);
  calc := bp_lines(it->'lines');
  if (calc->>'net')::numeric <= 0 then perform pc_err('จำนวนเงินจ่ายต้องมากกว่า 0 — ใส่ยอดในช่อง Dr./Cr. ก่อน'); end if;
  if abs((calc->>'dr')::numeric - (calc->>'cr')::numeric) >= 0.005 then
    perform pc_err('ยอด Dr. (' || pc_fmt((calc->>'dr')::numeric) || ') ไม่เท่ากับ Cr. (' || pc_fmt((calc->>'cr')::numeric) || ') — ตรวจรายการอีกครั้ง'); end if;
  v."Lines" := calc->'lines'; v."Net" := (calc->>'net')::numeric; v."Wht" := (calc->>'wht')::numeric; v."Amount" := v."Net" + v."Wht";
  v."No" := upper(left(btrim(coalesce(it->>'no', '')), 30));
  if v."No" = '' then v."No" := bp_next_no(v."Date", v."Method"); end if;
  if exists (select 1 from bp_vouchers where "No" = v."No" and "Id" <> v."Id")
     or exists (select 1 from bp_bills where "เลขที่ใบสำคัญจ่าย" = v."No") then
    perform pc_err('เลขที่ ' || v."No" || ' ถูกใช้ไปแล้ว — ลบช่องเลขที่ให้ว่าง ระบบจะออกเลขใหม่ให้'); end if;
  v."UpdatedBy" := usr; v."UpdatedAt" := pc_now();
  delete from bp_vouchers where "Id" = v."Id";
  insert into bp_vouchers select v.*;
  perform pc_audit(usr, case when isnew then 'bp:สร้างใบสำคัญจ่าย' else 'bp:แก้ไขใบสำคัญจ่าย' end, 'bp_vouchers', v."No", to_jsonb(v));
  return jsonb_build_object('success', true, 'id', v."Id", 'no', v."No", 'net', v."Net");
end $$;

create or replace function bp_gv_cancel(p jsonb, usr text) returns jsonb language plpgsql as $$
declare v bp_vouchers; reason text;
begin
  select * into v from bp_vouchers where "Id" = nullif(p->>'id', '')::bigint for update;
  if not found then perform pc_err('ไม่พบใบสำคัญจ่ายนี้'); end if;
  if v."Status" = 'ยกเลิก' then perform pc_err('ใบนี้ถูกยกเลิกไปแล้ว'); end if;
  reason := pc_req(p->>'reason', 'เหตุผลที่ยกเลิก', 300);
  update bp_vouchers set "Status" = 'ยกเลิก', "CancelReason" = reason, "UpdatedBy" = usr, "UpdatedAt" = pc_now() where "Id" = v."Id";
  perform pc_audit(usr, 'bp:ยกเลิกใบสำคัญจ่าย', 'bp_vouchers', v."No", jsonb_build_object('reason', reason, 'net', v."Net", 'payee', v."Payee"));
  return jsonb_build_object('success', true);
end $$;

-- ลบ (เฉพาะผู้ดูแลระบบ · เก็บสำเนาไว้ในประวัติ)
create or replace function bp_delete(p jsonb, usr text) returns jsonb language plpgsql as $$
declare kind text := coalesce(p->>'kind', ''); id bigint := nullif(p->>'id', '')::bigint; reason text; snap jsonb;
begin
  if not pc_is_admin() then perform pc_err('เฉพาะผู้ดูแลระบบเท่านั้นที่ลบรายการได้'); end if;
  reason := pc_req(p->>'reason', 'เหตุผลที่ลบ', 300);
  if kind = 'bill' then select to_jsonb(x) into snap from bp_bills x where "Id" = id; delete from bp_bills where "Id" = id;
  elsif kind = 'vendor' then select to_jsonb(x) into snap from bp_vendors x where "Id" = id; delete from bp_vendors where "Id" = id;
  elsif kind = 'voucher' then select to_jsonb(x) into snap from bp_vouchers x where "Id" = id; delete from bp_vouchers where "Id" = id;
  else perform pc_err('ไม่รู้จักประเภทที่จะลบ'); end if;
  if snap is null then perform pc_err('ไม่พบรายการที่จะลบ (อาจถูกลบไปแล้ว)'); end if;
  perform pc_audit(usr, 'bp:ลบ', kind, id::text, jsonb_build_object('reason', reason, 'snapshot', snap));
  return jsonb_build_object('success', true);
end $$;

-- จุดเรียกเดียวจากหน้าเว็บ: bp_api(action, payload)
create or replace function bp_api(action text, payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare usr text; p jsonb := coalesce(payload, '{}'); res jsonb;
begin
  usr := pc_user();
  perform pg_advisory_xact_lock(7311002);
  perform pc_dup(p->>'clientRequestId');
  res := case action
    when 'pay' then bp_pay(p, usr)
    when 'import' then bp_import(p, usr, false)
    when 'migrate' then bp_import(p, usr, true)
    when 'vendor' then bp_vendor_save(p, usr)
    when 'vendorImport' then bp_vendor_import(p, usr)
    when 'gvSave' then bp_gv_save(p, usr)
    when 'gvCancel' then bp_gv_cancel(p, usr)
    when 'delete' then bp_delete(p, usr)
    else null end;
  if res is null then perform pc_err('ไม่รู้จักคำสั่ง ' || coalesce(action, '')); end if;
  return res;
end $$;

do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname like 'bp\_%' loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;
grant execute on function bp_api(text, jsonb) to authenticated;

select 'ติดตั้งระบบจ่ายเช็คและใบสำคัญจ่ายเรียบร้อย ✓' as result;
