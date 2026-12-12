-- =====================================================================
-- ระบบเงินสดย่อย V-pack — ฐานข้อมูล Supabase (เวอร์ชัน 3.3)
-- วิธีใช้: Supabase → SQL Editor → New query → วางทั้งไฟล์ → Run
-- รันซ้ำได้ (ไม่ลบข้อมูลเดิม)
-- =====================================================================

-- ส่วนเสริมสำหรับส่ง LINE (pg_net) — ถ้าเปิดไม่ได้ ระบบยังใช้งานได้ปกติ แค่ไม่ส่ง LINE
do $$ begin create extension if not exists pg_net; exception when others then raise notice 'pg_net: %', sqlerrm; end $$;

-- ---------------------------------------------------------------------
-- ตาราง
-- ---------------------------------------------------------------------
create table if not exists pc_settings (
  "Key" text primary key,
  "Value" text not null default '',
  "Description" text not null default ''
);

create table if not exists pc_rounds (
  "RoundId" text primary key,
  "StartDate" date not null,
  "OpeningBalance" numeric(14,2) not null default 0,
  "OpeningBank" numeric(14,2) not null default 0,
  "StartNote" text not null default '',
  "Status" text not null,
  "CloseDate" date,
  "ClosingSystemBalance" numeric(14,2),
  "ClosingCountedCash" numeric(14,2),
  "ClosingDifference" numeric(14,2),
  "ClosingBank" numeric(14,2),
  "CloseNote" text not null default '',
  "CreatedAt" text not null default '',
  "CreatedBy" text not null default '',
  "ClosedAt" text not null default '',
  "ClosedBy" text not null default ''
);

create table if not exists pc_txns (
  "TxnId" text primary key,
  "RoundId" text not null references pc_rounds("RoundId"),
  "TxnType" text not null default 'ทดรองจ่าย',
  "RequestDate" date not null,
  "Requester" text not null,
  "Description" text not null,
  "Category" text not null,
  "RequestedAmount" numeric(14,2) not null,
  "PaidAmount" numeric(14,2),
  "PaidDate" date,
  "PayChannel" text not null default '',
  "Status" text not null,
  "ActualAmount" numeric(14,2),
  "ChangeReturned" numeric(14,2),
  "ExtraPaid" numeric(14,2),
  "ReceivedDate" date,
  "SettleChannel" text not null default '',
  "DocStatus" text not null default '',
  "VoucherNo" text not null default '',
  "DocLocation" text not null default '',
  "Difference" numeric(14,2),
  "DiffNote" text not null default '',
  "Note" text not null default '',
  "CancelReason" text not null default '',
  "Source" text not null default 'web',
  "LineUid" text not null default '',
  "CreatedAt" text not null default '',
  "CreatedBy" text not null default '',
  "UpdatedAt" text not null default '',
  "UpdatedBy" text not null default '',
  "ClosedAt" text not null default '',
  "CancelledAt" text not null default ''
);
alter table pc_txns add column if not exists "Payee" text not null default '';  -- จ่ายให้ (ชื่อร้าน/บริษัทตามบิล) ใช้พิมพ์ในใบสำคัญจ่าย
create index if not exists pc_txns_round on pc_txns("RoundId");

create table if not exists pc_topups (
  "TopupId" text primary key,
  "RoundId" text not null references pc_rounds("RoundId"),
  "TopupDate" date not null,
  "Amount" numeric(14,2) not null,
  "Channel" text not null default 'เงินสด',
  "Source" text not null default 'เบิกจากบริษัท',
  "SourceDetail" text not null default '',
  "Note" text not null default '',
  "CreatedAt" text not null default '',
  "CreatedBy" text not null default ''
);

create table if not exists pc_counts (
  "CountId" text primary key,
  "RoundId" text not null references pc_rounds("RoundId"),
  "CountDate" date not null,
  "CountedAmount" numeric(14,2) not null,
  "SystemBalance" numeric(14,2) not null,
  "Difference" numeric(14,2) not null,
  "Note" text not null default '',
  "CreatedAt" text not null default '',
  "CreatedBy" text not null default ''
);

create table if not exists pc_reports (
  "ReportId" text primary key,
  "RoundId" text not null references pc_rounds("RoundId"),
  "FromDate" date not null,
  "ToDate" date not null,
  "SuggestedTopup" numeric(14,2),
  "RequestedTopup" numeric(14,2),
  "NoteToManager" text not null default '',
  "CreatedAt" text not null default '',
  "CreatedBy" text not null default ''
);

create table if not exists pc_audit (
  "Id" bigserial primary key,
  "Timestamp" text not null,
  "User" text not null default '',
  "Action" text not null,
  "Entity" text not null default '',
  "EntityId" text not null default '',
  "Details" text not null default ''
);

-- พนักงาน (สำหรับขอเบิกผ่าน LINE)
create table if not exists pc_staff (
  "StaffId" text primary key,
  "Name" text not null,
  "Nick" text not null default '',
  "Dept" text not null default '',
  "LineUid" text not null default '',
  "LineName" text not null default '',
  "Active" boolean not null default true,
  "BoundAt" text not null default ''
);

-- ค่าลับ (token LINE) — ไม่มีใครอ่านผ่านหน้าเว็บได้
create table if not exists pc_secrets (
  k text primary key,
  v text not null default ''
);

-- กันกดบันทึกซ้ำ
create table if not exists pc_rids (
  rid text primary key,
  at timestamptz not null default now()
);

-- ---------------------------------------------------------------------
-- ค่าตั้งต้น (ข้อมูลตัวอย่าง — แก้ได้ในหน้า ตั้งค่า)
-- ---------------------------------------------------------------------
insert into pc_settings("Key","Value","Description") values
  ('companyName', '[ตัวอย่าง] ชื่อบริษัท', 'ชื่อบริษัทที่แสดงในรายงาน'),
  ('custodianName', '[ตัวอย่าง] ชื่อผู้ดูแลเงินสดย่อย', 'ชื่อผู้ดูแลเงินสดย่อย'),
  ('custodianEmail', '', 'อีเมลผู้ดูแล (แสดงในรายงาน)'),
  ('targetFloat', '', 'วงเงินสดย่อยเป้าหมาย (บาท)'),
  ('categories', 'อุปกรณ์สำนักงาน,ค่าเดินทาง,ค่าจัดส่ง,อื่น ๆ', 'หมวดค่าใช้จ่าย คั่นด้วยจุลภาค'),
  ('maxPerTxn', '2000', 'วงเงินสูงสุดต่อครั้ง (บาท) — ค่าตัวอย่าง'),
  ('lowAlert', '2000', 'เตือนเมื่อเงินกองกลางเหลือต่ำกว่า (บาท) — เว้นว่าง = ไม่เตือน'),
  ('pettyPolicy', 'ใช้ได้กับ: ค่าเครื่องเขียน/อุปกรณ์สำนักงานเล็กน้อย, ค่าเดินทาง ค่าวิน ค่าทางด่วน ค่าแท็กซี่, ค่าส่งเอกสาร/พัสดุ, ค่ารับรองเล็กน้อย, ค่าธรรมเนียมธนาคาร, ค่าซ่อมเล็กน้อย' || chr(10) ||
     'ห้ามใช้: ให้ยืมส่วนตัว, จ่ายเงินเดือน/ค่าแรง/OT, ซื้อวัตถุดิบหรือกระดาษผลิตจำนวนมาก, ซื้อทรัพย์สิน/เครื่องจักร' || chr(10) ||
     'ยอดเกินวงเงินต่อครั้ง: ไม่จ่ายจากเงินสดย่อย ให้ทำใบตั้งเบิกส่งเจ้านายอนุมัติ', 'ระเบียบการใช้เงินสดย่อย — ค่าตัวอย่าง'),
  ('adminUsers', 'admin', 'ผู้ใช้ที่ลบรายการได้ (ส่วนหน้า @ ของอีเมล คั่นด้วย ,)'),
  ('liffId', '', 'LIFF ID ของหน้าขอเบิกเงินผ่าน LINE'),
  ('notifyStaff', '', 'รหัสพนักงานที่รับแจ้งเตือน LINE (คั่นด้วย ,)'),
  ('lowAlertSent', '', 'ระบบใช้ — วันที่ส่งเตือนเงินเหลือน้อยล่าสุด'),
  ('seq_PC', '0', 'ระบบใช้ — ห้ามแก้ไข'),
  ('seq_R', '0', 'ระบบใช้ — ห้ามแก้ไข'),
  ('seq_T', '0', 'ระบบใช้ — ห้ามแก้ไข'),
  ('seq_C', '0', 'ระบบใช้ — ห้ามแก้ไข'),
  ('seq_RP', '0', 'ระบบใช้ — ห้ามแก้ไข')
on conflict ("Key") do nothing;

-- เงินรอจ่าย (รับเงินสดมาจ่ายแทนบริษัท) — แยกจากเงินกองกลาง
create table if not exists pc_holds (
  "HoldId" text primary key,
  "Purpose" text not null default '',          -- เป็นเงินค่าอะไร เช่น ค่าเช่าบ้าน เดือน 12
  "PayTo" text not null default '',            -- ตั้งใจจะจ่ายให้ใคร
  "Source" text not null default 'ถอนจากธนาคาร', -- ถอนจากธนาคาร / เจ้านายให้มา / อื่น ๆ
  "SourceDetail" text not null default '',     -- เลขที่เช็ค / รายละเอียด
  "Amount" numeric(14,2) not null,
  "ReceivedDate" date not null,
  "Holder" text not null default '',           -- ใครถือเงิน
  "Note" text not null default '',
  "Status" text not null default 'รอจ่าย',      -- รอจ่าย / จ่ายแล้ว / ยกเลิก
  "PaidDate" date,
  "PaidTo" text not null default '',
  "ReceiptNo" text not null default '',
  "PaidNote" text not null default '',
  "CancelReason" text not null default '',
  "CreatedAt" text not null default '',
  "CreatedBy" text not null default '',
  "PaidAt" text not null default '',
  "PaidBy" text not null default ''
);

-- ---------------------------------------------------------------------
-- สิทธิ์: อ่านได้เฉพาะผู้ที่ล็อกอิน / เขียนได้ผ่านฟังก์ชัน pc_api เท่านั้น
-- (ปิด "Allow new users to sign up" ไว้ → มีแค่บัญชีที่ผู้ดูแลสร้างให้)
-- ---------------------------------------------------------------------
do $$
declare t text;
begin
  foreach t in array array['pc_settings','pc_rounds','pc_txns','pc_topups','pc_counts','pc_reports','pc_audit','pc_rids','pc_staff','pc_secrets','pc_holds'] loop
    execute format('alter table %I enable row level security', t);
    execute format('revoke all on %I from anon, authenticated', t);
    if t not in ('pc_rids', 'pc_secrets') then
      execute format('grant select on %I to authenticated', t);
      execute format('drop policy if exists pc_read on %I', t);
      execute format('create policy pc_read on %I for select to authenticated using (true)', t);
    end if;
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- ตัวช่วย
-- ---------------------------------------------------------------------
create or replace function pc_err(msg text) returns void language plpgsql as $$
begin raise exception using message = msg, errcode = 'P0001'; end $$;

create or replace function pc_now() returns text language sql stable as $$
  select to_char(now() at time zone 'Asia/Bangkok', 'YYYY-MM-DD HH24:MI:SS') $$;

create or replace function pc_today() returns date language sql stable as $$
  select (now() at time zone 'Asia/Bangkok')::date $$;

create or replace function pc_th(d date) returns text language sql immutable as $$
  select case when d is null then '-' else to_char(d, 'DD/MM/') || (extract(year from d)::int + 543)::text end $$;

create or replace function pc_fmt(n numeric) returns text language sql immutable as $$
  select to_char(coalesce(n,0), 'FM999,999,999,990.00') $$;

create or replace function pc_txt(v text, label text, maxlen int default 500) returns text language plpgsql as $$
declare s text;
begin
  s := btrim(coalesce(v, ''));
  s := regexp_replace(s, '[\x01-\x08\x0B\x0C\x0E-\x1F]', '', 'g');
  if char_length(s) > maxlen then perform pc_err(label || ' ยาวเกิน ' || maxlen || ' ตัวอักษร'); end if;
  return s;
end $$;

create or replace function pc_req(v text, label text, maxlen int default 500) returns text language plpgsql as $$
declare s text;
begin
  s := pc_txt(v, label, maxlen);
  if s = '' then perform pc_err('กรุณากรอก' || label); end if;
  return s;
end $$;

create or replace function pc_code(v text, label text) returns text language plpgsql as $$
declare s text;
begin
  s := regexp_replace(btrim(coalesce(v, '')), '^[=+\-@]+', '');
  if char_length(s) > 50 then perform pc_err(label || ' ยาวเกิน 50 ตัวอักษร'); end if;
  return s;
end $$;

create or replace function pc_money(v text, label text, allow_zero boolean default false) returns numeric language plpgsql as $$
declare n numeric;
begin
  if v is null or btrim(v) = '' then perform pc_err('กรุณากรอก' || label); end if;
  begin n := replace(btrim(v), ',', '')::numeric;
  exception when others then perform pc_err(label || 'ต้องเป็นตัวเลข'); end;
  if allow_zero and n < 0 then perform pc_err(label || 'ต้องไม่ติดลบ'); end if;
  if not allow_zero and n <= 0 then perform pc_err(label || 'ต้องมากกว่า 0'); end if;
  if n > 10000000 then perform pc_err(label || 'สูงผิดปกติ กรุณาตรวจสอบ'); end if;
  return round(n, 2);
end $$;

create or replace function pc_date(v text, label text) returns date language plpgsql as $$
declare d date;
begin
  if v is null or btrim(v) = '' then perform pc_err('กรุณาระบุ' || label); end if;
  if btrim(v) !~ '^\d{4}-\d{2}-\d{2}$' then perform pc_err(label || 'ไม่ถูกต้อง'); end if;
  begin d := btrim(v)::date;
  exception when others then perform pc_err(label || 'ไม่ถูกต้อง'); end;
  if extract(year from d) < 2000 or extract(year from d) > 2100 then perform pc_err(label || 'ไม่ถูกต้อง'); end if;
  return d;
end $$;

create or replace function pc_bool(v text) returns boolean language sql immutable as $$
  select coalesce(lower(btrim(v)) in ('true', '1', 'on', 'yes'), false) $$;

create or replace function pc_ch(v text) returns text language sql immutable as $$
  select case when btrim(coalesce(v, '')) in ('โอน', 'bank') then 'โอน' else 'เงินสด' end $$;

create or replace function pc_doc(status text, other text) returns text language plpgsql as $$
declare s text := btrim(coalesce(status, ''));
begin
  if s not in ('ครบแล้ว', 'ขาดใบเสร็จ', 'รอลงนาม', 'อื่น ๆ') then perform pc_err('กรุณาเลือกสถานะเอกสาร'); end if;
  if s = 'อื่น ๆ' then return 'อื่น ๆ: ' || pc_req(other, 'รายละเอียดสถานะเอกสาร', 100); end if;
  return s;
end $$;

create or replace function pc_setting(k text) returns text language sql stable as $$
  select coalesce((select "Value" from pc_settings where "Key" = k), '') $$;

create or replace function pc_set_setting(k text, v text) returns void language sql as $$
  insert into pc_settings("Key", "Value") values (k, v)
  on conflict ("Key") do update set "Value" = excluded."Value" $$;

create or replace function pc_categories() returns text[] language sql stable as $$
  select coalesce(array_agg(btrim(x)) filter (where btrim(x) <> ''), '{}')
  from regexp_split_to_table(pc_setting('categories'), '[,\n]') as x $$;

create or replace function pc_public_settings() returns jsonb language sql stable as $$
  select jsonb_build_object(
    'companyName', pc_setting('companyName'), 'custodianName', pc_setting('custodianName'),
    'custodianEmail', pc_setting('custodianEmail'), 'targetFloat', pc_setting('targetFloat'),
    'categories', to_jsonb(pc_categories()), 'maxPerTxn', pc_setting('maxPerTxn'), 'lowAlert', pc_setting('lowAlert'), 'liffId', pc_setting('liffId'), 'notifyStaff', pc_setting('notifyStaff'),
    'pettyPolicy', pc_setting('pettyPolicy')) $$;

-- ผู้ใช้ที่ล็อกอิน (ใช้ส่วนหน้า @ ของอีเมลเป็นชื่อในประวัติ)
create or replace function pc_user() returns text language plpgsql stable as $$
declare e text;
begin
  if auth.uid() is null then perform pc_err('กรุณาเข้าสู่ระบบ'); end if;
  e := coalesce(auth.jwt() ->> 'email', '');
  return coalesce(nullif(split_part(e, '@', 1), ''), 'user');
end $$;

create or replace function pc_dup(rid text) returns void language plpgsql as $$
begin
  if rid is null or btrim(rid) = '' then return; end if;
  delete from pc_rids where at < now() - interval '2 days';
  insert into pc_rids(rid) values (left(rid, 100)) on conflict do nothing;
  if not found then perform pc_err('รายการนี้ถูกบันทึกไปแล้ว (ระบบป้องกันการกดบันทึกซ้ำ) กรุณารีเฟรชเพื่อตรวจสอบ'); end if;
end $$;

create or replace function pc_next_id(prefix text, pad int, tbl text, col text) returns text language plpgsql as $$
declare n int; id text; ex boolean;
begin
  n := coalesce(nullif(pc_setting('seq_' || prefix), '')::int, 0);
  loop
    n := n + 1;
    id := prefix || '-' || lpad(n::text, pad, '0');
    execute format('select exists(select 1 from %I where %I = $1)', tbl, col) into ex using id;
    exit when not ex;
  end loop;
  perform pc_set_setting('seq_' || prefix, n::text);
  return id;
end $$;

create or replace function pc_audit(usr text, act text, ent text, eid text, det jsonb) returns void language sql as $$
  insert into pc_audit("Timestamp", "User", "Action", "Entity", "EntityId", "Details")
  values (pc_now(), usr, act, coalesce(ent, ''), coalesce(eid, ''), coalesce(left(det::text, 40000), '')) $$;

create or replace function pc_open_round() returns pc_rounds language plpgsql as $$
declare r pc_rounds;
begin
  select * into r from pc_rounds where "Status" = 'เปิดอยู่' limit 1;
  if not found then perform pc_err('ยังไม่มีรอบเงินสดย่อยที่เปิดอยู่ กรุณาเปิดรอบใหม่ในหน้า "รอบเงิน / เติมเงิน" ก่อน'); end if;
  return r;
end $$;

-- ยอดเงินตามระบบของรอบ แยกช่องทาง (เงินสด / โอน) — null = รวม
create or replace function pc_balance(rid text, ch text) returns numeric language sql stable as $$
  with r as (select * from pc_rounds where "RoundId" = rid)
  select round(
    coalesce((select case when ch is null then "OpeningBalance" + "OpeningBank"
                          when ch = 'เงินสด' then "OpeningBalance" else "OpeningBank" end from r), 0)
    + coalesce((select sum("Amount") from pc_topups where "RoundId" = rid and (ch is null or pc_ch("Channel") = ch)), 0)
    - coalesce((select sum("PaidAmount") from pc_txns where "RoundId" = rid and "PaidAmount" is not null and (ch is null or pc_ch("PayChannel") = ch)), 0)
    - coalesce((select sum(coalesce("ExtraPaid", 0)) from pc_txns where "RoundId" = rid and "ReceivedDate" is not null
                and (ch is null or pc_ch(coalesce(nullif("SettleChannel", ''), "PayChannel")) = ch)), 0)
    + coalesce((select sum(coalesce("ChangeReturned", 0)) from pc_txns where "RoundId" = rid and "ReceivedDate" is not null
                and (ch is null or pc_ch(coalesce(nullif("SettleChannel", ''), "PayChannel")) = ch)), 0)
  , 2) $$;

create or replace function pc_ensure(rid text, amount numeric, ch text) returns void language plpgsql as $$
declare c text := pc_ch(ch); bal numeric; other numeric;
begin
  bal := pc_balance(rid, c);
  other := pc_balance(rid, case when c = 'โอน' then 'เงินสด' else 'โอน' end);
  if amount > bal + 0.001 then
    perform pc_err(case when c = 'โอน' then 'เงินในบัญชี (โอน) ตามระบบไม่พอจ่าย' else 'เงินสดในลิ้นชักตามระบบไม่พอจ่าย' end ||
      ' (คงเหลือ ' || pc_fmt(bal) || ' บาท)' ||
      case when other >= amount then ' — ลองเลือกจ่ายเป็น' || case when c = 'โอน' then 'เงินสด' else 'โอน' end || 'แทน'
           else ' — ถ้ามีการเบิกเงินเข้ากองกลางแล้ว กรุณาบันทึกก่อน' end);
  end if;
end $$;

-- ---------------------------------------------------------------------
-- รายการเบิก
-- ---------------------------------------------------------------------
create or replace function pc_create_txn(p jsonb, usr text) returns jsonb language plpgsql as $$
declare
  r pc_rounds; t pc_txns; reimb boolean := (p->>'txnType') = 'reimburse'; pd date; ts text := pc_now();
begin
  r := pc_open_round();
  t."TxnType" := case when reimb then 'สำรองจ่าย (เบิกคืน)' else 'ทดรองจ่าย' end;
  t."RequestDate" := pc_date(p->>'requestDate', case when reimb then 'วันที่พนักงานจ่ายเงิน (วันที่ในบิล)' else 'วันที่พนักงานแจ้งขอเบิก' end);
  t."Requester" := pc_req(p->>'requester', 'ชื่อพนักงาน', 100);
  t."Description" := pc_req(p->>'description', 'รายละเอียดการใช้เงิน', 500);
  t."Category" := pc_req(p->>'category', 'หมวดค่าใช้จ่าย', 100);
  t."RequestedAmount" := pc_money(p->>'requestedAmount', case when reimb then 'ยอดตามบิล' else 'จำนวนเงินที่ขอ' end);
  t."Note" := pc_txt(p->>'note', 'หมายเหตุ', 500);
  t."Status" := 'รอจ่ายเงิน';
  t."PayChannel" := ''; t."SettleChannel" := ''; t."DocStatus" := ''; t."VoucherNo" := ''; t."Payee" := ''; t."DocLocation" := '';
  if not (btrim(t."Category") = any(pc_categories())) then perform pc_err('หมวดค่าใช้จ่ายไม่ถูกต้อง'); end if;
  if reimb then
    if t."RequestDate" > pc_today() then perform pc_err('วันที่ในบิลต้องไม่เป็นวันในอนาคต'); end if;
    t."DocStatus" := pc_doc(p->>'docStatus', p->>'docOther');
    t."VoucherNo" := pc_code(p->>'voucherNo', 'เลขที่ใบเสร็จ');
    t."Payee" := pc_txt(p->>'payee', 'จ่ายให้ (ชื่อตามบิล)', 200);
    t."DocLocation" := pc_txt(p->>'docLocation', 'ตำแหน่ง/หมายเหตุเอกสาร', 300);
    if pc_bool(p->>'payNow') then
      pd := pc_date(p->>'paidDate', 'วันที่คืนเงินให้พนักงาน');
      if pd < t."RequestDate" then perform pc_err('วันที่คืนเงินต้องไม่ก่อนวันที่ในบิล'); end if;
      if pd < r."StartDate" then perform pc_err('วันที่คืนเงินต้องไม่ก่อนวันเริ่มรอบ (' || pc_th(r."StartDate") || ')'); end if;
      t."PayChannel" := pc_ch(p->>'payChannel'); t."SettleChannel" := t."PayChannel";
      perform pc_ensure(r."RoundId", t."RequestedAmount", t."PayChannel");
      t."PaidAmount" := t."RequestedAmount"; t."PaidDate" := pd; t."ActualAmount" := t."RequestedAmount";
      t."ChangeReturned" := 0; t."ExtraPaid" := 0; t."ReceivedDate" := pd; t."Difference" := 0;
      t."Status" := 'ปิดรายการแล้ว'; t."ClosedAt" := ts;
    end if;
  elsif pc_bool(p->>'payNow') then
    t."PaidAmount" := pc_money(p->>'paidAmount', 'จำนวนเงินที่จ่ายจริง');
    t."PaidDate" := pc_date(p->>'paidDate', 'วันที่จ่ายเงิน');
    if t."PaidDate" < t."RequestDate" then perform pc_err('วันที่จ่ายเงินต้องไม่ก่อนวันที่แจ้งขอเบิก'); end if;
    if t."PaidDate" < r."StartDate" then perform pc_err('วันที่จ่ายเงินต้องไม่ก่อนวันเริ่มรอบ (' || pc_th(r."StartDate") || ')'); end if;
    t."PayChannel" := pc_ch(p->>'payChannel');
    perform pc_ensure(r."RoundId", t."PaidAmount", t."PayChannel");
    t."Status" := 'จ่ายเงินแล้ว — รอซื้อหรือรอส่งบิล';
  end if;
  -- เลขที่รายการ = เลขใบสำคัญจ่ายเงินสดย่อย ตามสมุด PE ของ Autoflight: PE + ปี พ.ศ. 2 หลัก + เดือน + ลำดับ เช่น PE6911-001 (เริ่มใหม่ทุกเดือน)
  t."TxnId" := pc_next_id('PE' || right((extract(year from t."RequestDate")::int + 543)::text, 2) || to_char(t."RequestDate", 'MM'), 3, 'pc_txns', 'TxnId');
  t."RoundId" := r."RoundId";
  t."DiffNote" := ''; t."CancelReason" := ''; t."Source" := coalesce(nullif(p->>'source', ''), 'web'); t."LineUid" := coalesce(p->>'lineUid', '');
  t."CreatedAt" := ts; t."CreatedBy" := usr; t."UpdatedAt" := ts; t."UpdatedBy" := usr;
  t."ClosedAt" := coalesce(t."ClosedAt", ''); t."CancelledAt" := '';
  insert into pc_txns select t.*;
  perform pc_audit(usr, case when reimb then 'สร้างรายการเบิกคืน (สำรองจ่าย)' else 'สร้างรายการขอเบิก' end, 'Transaction', t."TxnId",
    jsonb_build_object('Requester', t."Requester", 'Description', t."Description", 'Category', t."Category", 'Amount', t."RequestedAmount"));
  if pc_bool(p->>'payNow') then
    perform pc_audit(usr, case when reimb then 'คืนเงินพนักงาน (สำรองจ่าย)' else 'จ่ายเงินทดรอง' end, 'Transaction', t."TxnId",
      jsonb_build_object('PaidAmount', t."PaidAmount", 'PaidDate', t."PaidDate", 'Channel', t."PayChannel"));
  end if;
  return jsonb_build_object('txnId', t."TxnId", 'status', t."Status");
end $$;

create or replace function pc_get_txn(id text) returns pc_txns language plpgsql as $$
declare t pc_txns;
begin
  select * into t from pc_txns where "TxnId" = btrim(coalesce(id, '')) for update;
  if not found then perform pc_err('ไม่พบรายการ ' || coalesce(id, '')); end if;
  return t;
end $$;

create or replace function pc_pay_txn(p jsonb, usr text) returns jsonb language plpgsql as $$
declare t pc_txns; r pc_rounds; amt numeric; d date; ch text; reimb boolean;
begin
  t := pc_get_txn(p->>'txnId'); reimb := t."TxnType" = 'สำรองจ่าย (เบิกคืน)';
  if t."Status" <> 'รอจ่ายเงิน' then perform pc_err('จ่ายเงินได้เฉพาะรายการสถานะ "รอจ่ายเงิน"'); end if;
  r := pc_open_round();
  if t."RoundId" <> r."RoundId" then perform pc_err('รายการนี้ไม่อยู่ในรอบปัจจุบัน'); end if;
  amt := pc_money(p->>'paidAmount', 'จำนวนเงินที่จ่ายจริง');
  d := pc_date(p->>'paidDate', 'วันที่จ่ายเงิน');
  if d < t."RequestDate" then perform pc_err('วันที่จ่ายเงินต้องไม่ก่อน' || case when reimb then 'วันที่ในบิล' else 'วันที่แจ้งขอเบิก' end); end if;
  if d < r."StartDate" then perform pc_err('วันที่จ่ายเงินต้องไม่ก่อนวันเริ่มรอบ (' || pc_th(r."StartDate") || ')'); end if;
  if reimb and amt <> t."RequestedAmount" then
    perform pc_err('ยอดคืนเงินต้องเท่ากับยอดตามบิล (' || pc_fmt(t."RequestedAmount") || ' บาท) — ถ้ายอดบิลผิดให้แก้ไขรายการก่อน');
  end if;
  ch := pc_ch(p->>'payChannel');
  perform pc_ensure(r."RoundId", amt, ch);
  if reimb then
    update pc_txns set "PayChannel" = ch, "SettleChannel" = ch, "PaidAmount" = amt, "PaidDate" = d, "ActualAmount" = amt,
      "ChangeReturned" = 0, "ExtraPaid" = 0, "ReceivedDate" = d, "Difference" = 0, "Status" = 'ปิดรายการแล้ว', "ClosedAt" = pc_now(),
      "UpdatedAt" = pc_now(), "UpdatedBy" = usr where "TxnId" = t."TxnId";
  else
    update pc_txns set "PayChannel" = ch, "PaidAmount" = amt, "PaidDate" = d, "Status" = 'จ่ายเงินแล้ว — รอซื้อหรือรอส่งบิล',
      "UpdatedAt" = pc_now(), "UpdatedBy" = usr where "TxnId" = t."TxnId";
  end if;
  perform pc_audit(usr, case when reimb then 'คืนเงินพนักงาน (สำรองจ่าย)' else 'จ่ายเงินทดรอง' end, 'Transaction', t."TxnId",
    jsonb_build_object('PaidAmount', amt, 'PaidDate', d, 'Channel', ch));
  return jsonb_build_object('txnId', t."TxnId");
end $$;

create or replace function pc_record_bill(p jsonb, usr text) returns jsonb language plpgsql as $$
declare
  t pc_txns; r pc_rounds; actual numeric; chg numeric; extra numeric; rd date; doc text; diff numeric; dnote text;
  sch text; old_sch text; bal_new numeric; bal_old numeric; close_now boolean := pc_bool(p->>'closeNow'); st text;
begin
  t := pc_get_txn(p->>'txnId');
  if t."Status" not in ('จ่ายเงินแล้ว — รอซื้อหรือรอส่งบิล', 'ส่งบิลแล้ว — รอตรวจ') then perform pc_err('บันทึกบิลได้เฉพาะรายการที่จ่ายเงินแล้วและยังไม่ปิด'); end if;
  select * into r from pc_rounds where "RoundId" = t."RoundId";
  if not found or r."Status" <> 'เปิดอยู่' then perform pc_err('รอบของรายการนี้ปิดไปแล้ว'); end if;
  actual := pc_money(p->>'actualAmount', 'ยอดใช้จริงตามบิล', true);
  chg := pc_money(p->>'changeReturned', 'เงินทอนที่คืน', true);
  extra := pc_money(coalesce(nullif(btrim(p->>'extraPaid'), ''), '0'), 'เงินที่จ่ายเพิ่มให้พนักงาน', true);
  rd := pc_date(p->>'receivedDate', 'วันที่รับบิลและเงินทอน');
  if rd < t."PaidDate" then perform pc_err('วันที่รับบิลต้องไม่ก่อนวันที่จ่ายเงิน (' || pc_th(t."PaidDate") || ')'); end if;
  doc := pc_doc(p->>'docStatus', p->>'docOther');
  diff := round(t."PaidAmount" + extra - actual - chg, 2);
  dnote := pc_txt(p->>'diffNote', 'หมายเหตุส่วนต่าง', 500);
  if diff <> 0 and char_length(dnote) < 3 then
    perform pc_err('ยอดเงินไม่สมดุล (ต่าง ' || pc_fmt(diff) || ' บาท) กรุณาระบุหมายเหตุอธิบายส่วนต่าง');
  end if;
  old_sch := pc_ch(coalesce(nullif(t."SettleChannel", ''), t."PayChannel"));
  sch := case when btrim(coalesce(p->>'settleChannel', '')) <> '' then pc_ch(p->>'settleChannel') else old_sch end;
  bal_new := pc_balance(r."RoundId", sch) - extra + chg;
  if old_sch = sch then bal_new := bal_new + coalesce(t."ExtraPaid", 0) - coalesce(t."ChangeReturned", 0); end if;
  if round(bal_new, 2) < 0 then
    perform pc_err(case when sch = 'โอน' then 'เงินในบัญชี (โอน)' else 'เงินสดในลิ้นชัก' end || 'ตามระบบไม่พอสำหรับจ่ายเพิ่ม (คงเหลือ ' || pc_fmt(pc_balance(r."RoundId", sch)) || ' บาท)');
  end if;
  if old_sch <> sch then
    bal_old := pc_balance(r."RoundId", old_sch) + coalesce(t."ExtraPaid", 0) - coalesce(t."ChangeReturned", 0);
    if round(bal_old, 2) < 0 then perform pc_err('เปลี่ยนช่องทางเงินทอนไม่ได้ เพราะยอด' || case when old_sch = 'โอน' then 'เงินในบัญชี (โอน)' else 'เงินสดในลิ้นชัก' end || 'จะติดลบ'); end if;
  end if;
  st := case when close_now then 'ปิดรายการแล้ว' else 'ส่งบิลแล้ว — รอตรวจ' end;
  update pc_txns set "ActualAmount" = actual, "ChangeReturned" = chg, "ExtraPaid" = extra, "ReceivedDate" = rd, "SettleChannel" = sch,
    "DocStatus" = doc, "VoucherNo" = pc_code(p->>'voucherNo', 'เลขที่ใบเสร็จ'),
    "Payee" = case when p ? 'payee' then pc_txt(p->>'payee', 'จ่ายให้ (ชื่อตามบิล)', 200) else "Payee" end, "DocLocation" = pc_txt(p->>'docLocation', 'ตำแหน่ง/หมายเหตุเอกสาร', 300),
    "Note" = pc_txt(p->>'note', 'หมายเหตุ', 500), "Difference" = diff, "DiffNote" = dnote, "Status" = st,
    "ClosedAt" = case when close_now then pc_now() else "ClosedAt" end, "UpdatedAt" = pc_now(), "UpdatedBy" = usr
  where "TxnId" = t."TxnId";
  perform pc_audit(usr, case when t."Status" = 'ส่งบิลแล้ว — รอตรวจ' then 'แก้ไขบิล/เงินทอน' else 'บันทึกบิล/เงินทอน' end, 'Transaction', t."TxnId",
    jsonb_build_object('before', jsonb_build_object('ActualAmount', t."ActualAmount", 'ChangeReturned', t."ChangeReturned", 'ExtraPaid', t."ExtraPaid",
      'ReceivedDate', t."ReceivedDate", 'DocStatus', t."DocStatus", 'Status', t."Status"),
    'after', jsonb_build_object('ActualAmount', actual, 'ChangeReturned', chg, 'ExtraPaid', extra, 'ReceivedDate', rd, 'SettleChannel', sch,
      'DocStatus', doc, 'Difference', diff, 'DiffNote', dnote)));
  if close_now then perform pc_audit(usr, 'ปิดรายการ', 'Transaction', t."TxnId", jsonb_build_object('Difference', diff, 'DocStatus', doc)); end if;
  return jsonb_build_object('txnId', t."TxnId", 'status', st, 'diff', diff);
end $$;

create or replace function pc_close_txn(p jsonb, usr text) returns jsonb language plpgsql as $$
declare t pc_txns;
begin
  t := pc_get_txn(p->>'txnId');
  if t."Status" <> 'ส่งบิลแล้ว — รอตรวจ' then perform pc_err('ปิดรายการได้เฉพาะรายการสถานะ "ส่งบิลแล้ว — รอตรวจ"'); end if;
  if coalesce(t."Difference", 0) <> 0 and t."DiffNote" = '' then perform pc_err('รายการนี้ยอดเงินไม่สมดุลและยังไม่มีหมายเหตุ กรุณาแก้บิลก่อน'); end if;
  update pc_txns set "Status" = 'ปิดรายการแล้ว', "ClosedAt" = pc_now(), "UpdatedAt" = pc_now(), "UpdatedBy" = usr where "TxnId" = t."TxnId";
  perform pc_audit(usr, 'ปิดรายการ', 'Transaction', t."TxnId", jsonb_build_object('Difference', t."Difference", 'DocStatus', t."DocStatus"));
  return jsonb_build_object('txnId', t."TxnId");
end $$;

create or replace function pc_cancel_txn(p jsonb, usr text) returns jsonb language plpgsql as $$
declare t pc_txns; r pc_rounds; reason text; refund numeric; rd date; det jsonb; diff numeric;
begin
  t := pc_get_txn(p->>'txnId');
  reason := pc_req(p->>'reason', 'เหตุผลการยกเลิก', 500);
  if char_length(reason) < 3 then perform pc_err('กรุณาระบุเหตุผลการยกเลิกให้ชัดเจน'); end if;
  det := jsonb_build_object('fromStatus', t."Status", 'reason', reason);
  if t."Status" = 'รอจ่ายเงิน' then
    update pc_txns set "Status" = 'ยกเลิก', "CancelReason" = reason, "CancelledAt" = pc_now(), "UpdatedAt" = pc_now(), "UpdatedBy" = usr where "TxnId" = t."TxnId";
  elsif t."Status" = 'จ่ายเงินแล้ว — รอซื้อหรือรอส่งบิล' then
    select * into r from pc_rounds where "RoundId" = t."RoundId";
    if not found or r."Status" <> 'เปิดอยู่' then perform pc_err('รอบของรายการนี้ปิดไปแล้ว'); end if;
    refund := pc_money(p->>'refundAmount', 'เงินที่ได้รับคืน', true);
    rd := pc_date(p->>'refundDate', 'วันที่รับเงินคืน');
    if rd < t."PaidDate" then perform pc_err('วันที่รับเงินคืนต้องไม่ก่อนวันที่จ่ายเงิน'); end if;
    diff := round(t."PaidAmount" + coalesce(t."ExtraPaid", 0) - refund, 2);
    update pc_txns set "ChangeReturned" = refund, "ReceivedDate" = rd, "ActualAmount" = null,
      "SettleChannel" = case when btrim(coalesce(p->>'refundChannel', '')) <> '' then pc_ch(p->>'refundChannel') else pc_ch("PayChannel") end,
      "Difference" = diff, "DiffNote" = case when diff <> 0 then 'ยกเลิก — ' || reason else "DiffNote" end,
      "Status" = 'ยกเลิก', "CancelReason" = reason, "CancelledAt" = pc_now(), "UpdatedAt" = pc_now(), "UpdatedBy" = usr
    where "TxnId" = t."TxnId";
    det := det || jsonb_build_object('refund', refund, 'refundDate', rd, 'difference', diff);
  else
    perform pc_err('ยกเลิกได้เฉพาะรายการที่ยังไม่ส่งบิล (รายการที่ส่งบิลแล้วให้ใช้ "แก้บิล" แทน)');
  end if;
  perform pc_audit(usr, 'ยกเลิกรายการ', 'Transaction', t."TxnId", det);
  return jsonb_build_object('txnId', t."TxnId");
end $$;

create or replace function pc_update_txn(p jsonb, usr text) returns jsonb language plpgsql as $$
declare
  t pc_txns; n pc_txns; r pc_rounds; changes jsonb := '{}'; cat text; cats text[] := pc_categories();
  amt numeric; d date; old_ch text; new_ch text; inc numeric; k text; ov text; nv text;
begin
  t := pc_get_txn(p->>'txnId'); n := t;
  if t."Status" = 'ยกเลิก' then perform pc_err('รายการที่ยกเลิกแล้วแก้ไขไม่ได้'); end if;
  if p ? 'payee' then n."Payee" := pc_txt(p->>'payee', 'จ่ายให้ (ชื่อตามบิล)', 200); end if;
  if t."Status" in ('รอจ่ายเงิน', 'จ่ายเงินแล้ว — รอซื้อหรือรอส่งบิล') then
    n."RequestDate" := pc_date(p->>'requestDate', 'วันที่พนักงานแจ้งขอเบิก');
    n."Requester" := pc_req(p->>'requester', 'ชื่อพนักงานผู้ขอเบิก', 100);
    n."Description" := pc_req(p->>'description', 'รายละเอียดการใช้เงิน', 500);
    cat := pc_req(p->>'category', 'หมวดค่าใช้จ่าย', 100);
    if not (btrim(cat) = any(cats)) and btrim(cat) <> btrim(t."Category") then perform pc_err('หมวดค่าใช้จ่ายไม่ถูกต้อง'); end if;
    n."Category" := cat;
    n."RequestedAmount" := pc_money(p->>'requestedAmount', 'จำนวนเงินที่ขอ');
    n."Note" := pc_txt(p->>'note', 'หมายเหตุ', 500);
  end if;
  if t."TxnType" = 'สำรองจ่าย (เบิกคืน)' and t."Status" = 'รอจ่ายเงิน' then
    n."DocStatus" := pc_doc(p->>'docStatus', p->>'docOther');
    n."VoucherNo" := pc_code(p->>'voucherNo', 'เลขที่ใบเสร็จ');
    n."DocLocation" := pc_txt(p->>'docLocation', 'ตำแหน่ง/หมายเหตุเอกสาร', 300);
  end if;
  if t."Status" = 'จ่ายเงินแล้ว — รอซื้อหรือรอส่งบิล' then
    r := pc_open_round();
    if t."RoundId" <> r."RoundId" then perform pc_err('รายการนี้ไม่อยู่ในรอบปัจจุบัน'); end if;
    amt := pc_money(p->>'paidAmount', 'จำนวนเงินที่จ่ายจริง');
    d := pc_date(p->>'paidDate', 'วันที่จ่ายเงิน');
    if d < r."StartDate" then perform pc_err('วันที่จ่ายเงินต้องไม่ก่อนวันเริ่มรอบ'); end if;
    old_ch := pc_ch(t."PayChannel");
    new_ch := case when btrim(coalesce(p->>'payChannel', '')) <> '' then pc_ch(p->>'payChannel') else old_ch end;
    if new_ch <> old_ch then perform pc_ensure(r."RoundId", amt, new_ch);
    else inc := round(amt - t."PaidAmount", 2); if inc > 0 then perform pc_ensure(r."RoundId", inc, old_ch); end if; end if;
    n."PayChannel" := new_ch; n."PaidAmount" := amt; n."PaidDate" := d;
    if d < n."RequestDate" then perform pc_err('วันที่จ่ายเงินต้องไม่ก่อนวันที่แจ้งขอเบิก'); end if;
  end if;
  if t."Status" in ('ส่งบิลแล้ว — รอตรวจ', 'ปิดรายการแล้ว') then
    n."Description" := pc_req(p->>'description', 'รายละเอียดการใช้เงิน', 500);
    cat := pc_req(p->>'category', 'หมวดค่าใช้จ่าย', 100);
    if not (btrim(cat) = any(cats)) and btrim(cat) <> btrim(t."Category") then perform pc_err('หมวดค่าใช้จ่ายไม่ถูกต้อง'); end if;
    n."Category" := cat;
    n."Note" := pc_txt(p->>'note', 'หมายเหตุ', 500);
    n."DocStatus" := pc_doc(p->>'docStatus', p->>'docOther');
    n."VoucherNo" := pc_code(p->>'voucherNo', 'เลขที่ใบเสร็จ');
    n."DocLocation" := pc_txt(p->>'docLocation', 'ตำแหน่ง/หมายเหตุเอกสาร', 300);
  end if;
  foreach k in array array['RequestDate','Requester','Description','Category','RequestedAmount','Note','DocStatus','VoucherNo','Payee','DocLocation','PayChannel','PaidAmount','PaidDate'] loop
    ov := to_jsonb(t) ->> k; nv := to_jsonb(n) ->> k;
    if (to_jsonb(t) -> k) is distinct from (to_jsonb(n) -> k) then changes := changes || jsonb_build_object(k, jsonb_build_object('from', ov, 'to', nv)); end if;
  end loop;
  if changes = '{}'::jsonb then perform pc_err('ไม่มีข้อมูลที่เปลี่ยนแปลง'); end if;
  update pc_txns set "RequestDate" = n."RequestDate", "Requester" = n."Requester", "Description" = n."Description", "Category" = n."Category",
    "RequestedAmount" = n."RequestedAmount", "Note" = n."Note", "DocStatus" = n."DocStatus", "VoucherNo" = n."VoucherNo", "Payee" = n."Payee",
    "DocLocation" = n."DocLocation", "PayChannel" = n."PayChannel", "PaidAmount" = n."PaidAmount", "PaidDate" = n."PaidDate",
    "UpdatedAt" = pc_now(), "UpdatedBy" = usr
  where "TxnId" = t."TxnId";
  perform pc_audit(usr, 'แก้ไขรายการ', 'Transaction', t."TxnId", jsonb_build_object('changes', changes));
  return jsonb_build_object('txnId', t."TxnId");
end $$;

-- ---------------------------------------------------------------------
-- รอบเงิน / เงินเข้ากองกลาง / นับเงิน
-- ---------------------------------------------------------------------
create or replace function pc_open_round_act(p jsonb, usr text) returns jsonb language plpgsql as $$
declare sd date; ob numeric; obk numeric; note text; last pc_rounds; id text; t record;
begin
  if exists(select 1 from pc_rounds where "Status" = 'เปิดอยู่') then perform pc_err('มีรอบที่เปิดอยู่แล้ว ต้องปิดรอบเดิมก่อนเปิดรอบใหม่'); end if;
  sd := pc_date(p->>'startDate', 'วันที่เริ่มรอบ');
  ob := pc_money(p->>'openingBalance', 'ยอดเงินสดต้นรอบ', true);
  obk := pc_money(coalesce(nullif(btrim(p->>'openingBank'), ''), '0'), 'ยอดเงินในบัญชีต้นรอบ', true);
  note := pc_txt(p->>'note', 'หมายเหตุ', 500);
  select * into last from pc_rounds where "Status" = 'ปิดแล้ว' order by "RoundId" desc limit 1;
  if found and last."CloseDate" is not null and sd < last."CloseDate" then
    perform pc_err('วันที่เริ่มรอบต้องไม่ก่อนวันปิดรอบก่อนหน้า (' || pc_th(last."CloseDate") || ')');
  end if;
  id := pc_next_id('R', 3, 'pc_rounds', 'RoundId');
  insert into pc_rounds("RoundId", "StartDate", "OpeningBalance", "OpeningBank", "StartNote", "Status", "CreatedAt", "CreatedBy")
  values (id, sd, ob, obk, note, 'เปิดอยู่', pc_now(), usr);
  perform pc_audit(usr, 'เปิดรอบใหม่', 'Round', id, jsonb_build_object('StartDate', sd, 'OpeningBalance', ob, 'OpeningBank', obk, 'Note', note,
    'previousRound', coalesce(last."RoundId", ''), 'previousCounted', last."ClosingCountedCash"));
  for t in select "TxnId", "RoundId" from pc_txns where "Status" = 'รอจ่ายเงิน' and "RoundId" <> id loop
    update pc_txns set "RoundId" = id, "UpdatedAt" = pc_now(), "UpdatedBy" = usr where "TxnId" = t."TxnId";
    perform pc_audit(usr, 'ย้ายรายการรอจ่ายไปรอบใหม่', 'Transaction', t."TxnId", jsonb_build_object('fromRound', t."RoundId", 'toRound', id));
  end loop;
  return jsonb_build_object('roundId', id);
end $$;

create or replace function pc_add_topup(p jsonb, usr text) returns jsonb language plpgsql as $$
declare r pc_rounds; d date; amt numeric; note text; ch text; src text; det text; id text;
begin
  r := pc_open_round();
  d := pc_date(p->>'topupDate', 'วันที่เติมเงิน');
  if d < r."StartDate" then perform pc_err('วันที่เติมเงินต้องไม่ก่อนวันเริ่มรอบ (' || pc_th(r."StartDate") || ')'); end if;
  amt := pc_money(p->>'amount', 'จำนวนเงินที่เติม');
  note := pc_txt(p->>'note', 'หมายเหตุ', 500);
  ch := pc_ch(p->>'channel');
  src := coalesce(nullif(btrim(p->>'source'), ''), 'เบิกจากบริษัท');
  if src not in ('เบิกจากบริษัท', 'ลูกค้าชำระเงินสด', 'อื่น ๆ') then perform pc_err('แหล่งที่มาของเงินไม่ถูกต้อง'); end if;
  det := pc_txt(p->>'sourceDetail', 'รายละเอียดแหล่งเงิน', 300);
  if src <> 'เบิกจากบริษัท' and char_length(det) < 2 then
    perform pc_err(case when src = 'ลูกค้าชำระเงินสด' then 'กรุณาระบุชื่อลูกค้า / เลขที่บิล ที่ชำระเงินสดมา' else 'กรุณาระบุว่าได้เงินมาจากไหน' end);
  end if;
  id := pc_next_id('T', 4, 'pc_topups', 'TopupId');
  insert into pc_topups values (id, r."RoundId", d, amt, ch, src, det, note, pc_now(), usr);
  perform pc_audit(usr, 'เบิกเงินเข้ากองกลาง', 'Topup', id, jsonb_build_object('RoundId', r."RoundId", 'TopupDate', d, 'Amount', amt,
    'Channel', ch, 'Source', src, 'SourceDetail', det, 'Note', note));
  return jsonb_build_object('topupId', id);
end $$;

create or replace function pc_add_count(p jsonb, usr text) returns jsonb language plpgsql as $$
declare r pc_rounds; d date; counted numeric; note text; sys numeric; diff numeric; id text;
begin
  r := pc_open_round();
  d := pc_date(p->>'countDate', 'วันที่นับเงิน');
  if d < r."StartDate" then perform pc_err('วันที่นับเงินต้องไม่ก่อนวันเริ่มรอบ'); end if;
  counted := pc_money(p->>'countedAmount', 'ยอดเงินสดที่นับได้', true);
  note := pc_txt(p->>'note', 'หมายเหตุ', 500);
  sys := pc_balance(r."RoundId", 'เงินสด');
  diff := round(counted - sys, 2);
  if diff <> 0 and char_length(note) < 3 then perform pc_err('ยอดนับจริงต่างจากยอดตามระบบ ' || pc_fmt(diff) || ' บาท กรุณาระบุหมายเหตุ'); end if;
  id := pc_next_id('C', 4, 'pc_counts', 'CountId');
  insert into pc_counts values (id, r."RoundId", d, counted, sys, diff, note, pc_now(), usr);
  perform pc_audit(usr, 'บันทึกการนับเงินสด', 'CashCount', id, jsonb_build_object('CountDate', d, 'Counted', counted, 'System', sys, 'Difference', diff, 'Note', note));
  return jsonb_build_object('countId', id, 'system', sys, 'diff', diff);
end $$;

create or replace function pc_close_round_act(p jsonb, usr text) returns jsonb language plpgsql as $$
declare r pc_rounds; ids text; cnt int; cd date; counted numeric; note text; sys numeric; bank numeric; diff numeric; cid text;
begin
  r := pc_open_round();
  select count(*), string_agg("TxnId", ', ' order by "TxnId") into cnt, ids from pc_txns
    where "RoundId" = r."RoundId" and "Status" in ('จ่ายเงินแล้ว — รอซื้อหรือรอส่งบิล', 'ส่งบิลแล้ว — รอตรวจ');
  if cnt > 0 then perform pc_err('ยังมีเงินทดรองค้างเคลียร์ ' || cnt || ' รายการ (' || left(ids, 200) || ') กรุณาปิดหรือยกเลิกก่อนปิดรอบ'); end if;
  cd := pc_date(p->>'closeDate', 'วันที่ปิดรอบ');
  if cd < r."StartDate" then perform pc_err('วันที่ปิดรอบต้องไม่ก่อนวันเริ่มรอบ'); end if;
  counted := pc_money(p->>'countedAmount', 'ยอดเงินสดที่นับได้ตอนปิดรอบ', true);
  note := pc_txt(p->>'note', 'หมายเหตุ', 500);
  sys := pc_balance(r."RoundId", 'เงินสด');
  bank := pc_balance(r."RoundId", 'โอน');
  diff := round(counted - sys, 2);
  if diff <> 0 and char_length(note) < 3 then perform pc_err('ยอดนับจริงต่างจากยอดตามระบบ ' || pc_fmt(diff) || ' บาท กรุณาระบุหมายเหตุ'); end if;
  cid := pc_next_id('C', 4, 'pc_counts', 'CountId');
  insert into pc_counts values (cid, r."RoundId", cd, counted, sys, diff, 'นับตอนปิดรอบ' || case when note <> '' then ' — ' || note else '' end, pc_now(), usr);
  update pc_rounds set "Status" = 'ปิดแล้ว', "CloseDate" = cd, "ClosingSystemBalance" = sys, "ClosingCountedCash" = counted,
    "ClosingDifference" = diff, "ClosingBank" = bank, "CloseNote" = note, "ClosedAt" = pc_now(), "ClosedBy" = usr
  where "RoundId" = r."RoundId";
  perform pc_audit(usr, 'ปิดรอบ', 'Round', r."RoundId", jsonb_build_object('CloseDate', cd, 'System', sys, 'Counted', counted, 'Difference', diff, 'Bank', bank, 'Note', note));
  return jsonb_build_object('roundId', r."RoundId", 'system', sys, 'counted', counted, 'diff', diff, 'bank', bank);
end $$;

-- ---------------------------------------------------------------------
-- รายงาน / ตั้งค่า
-- ---------------------------------------------------------------------
create or replace function pc_create_report(p jsonb, usr text) returns jsonb language plpgsql as $$
declare r pc_rounds; f date; t date; req numeric; sug numeric; note text; id text; ts text := pc_now();
begin
  if not pc_bool(p->>'confirmed') then perform pc_err('กรุณาติ๊กยืนยันจำนวนเงินที่ขอเติมก่อนสร้างรายงาน'); end if;
  select * into r from pc_rounds where "RoundId" = btrim(coalesce(p->>'roundId', ''));
  if not found then perform pc_err('กรุณาเลือกรอบเงินสดย่อย'); end if;
  f := pc_date(p->>'fromDate', 'วันที่เริ่มต้นรายงาน');
  t := pc_date(p->>'toDate', 'วันที่สิ้นสุดรายงาน');
  if f > t then perform pc_err('ช่วงวันที่ไม่ถูกต้อง (วันเริ่มต้องไม่หลังวันสิ้นสุด)'); end if;
  req := pc_money(p->>'requestedTopup', 'จำนวนเงินที่ขอเติม', true);
  sug := pc_money(coalesce(nullif(btrim(p->>'suggested'), ''), '0'), 'ยอดแนะนำ', true);
  note := pc_txt(p->>'noteToManager', 'หมายเหตุสำหรับหัวหน้า', 1000);
  id := pc_next_id('RP', 4, 'pc_reports', 'ReportId');
  insert into pc_reports values (id, r."RoundId", f, t, sug, req, note, ts, usr);
  perform pc_audit(usr, 'สร้างรายงานขอเติมเงิน', 'Report', id, jsonb_build_object('RoundId', r."RoundId", 'From', f, 'To', t, 'Suggested', sug, 'Requested', req));
  return jsonb_build_object('reportId', id, 'createdAt', ts, 'requestedTopup', req, 'noteToManager', note);
end $$;

create or replace function pc_save_settings(p jsonb, usr text) returns jsonb language plpgsql as $$
declare nx jsonb := '{}'; changes jsonb := '{}'; k text; cats text[]; c text; uniq text[] := '{}'; em text;
begin
  nx := nx || jsonb_build_object('companyName', pc_req(p->>'companyName', 'ชื่อบริษัท', 200));
  nx := nx || jsonb_build_object('custodianName', pc_txt(p->>'custodianName', 'ชื่อผู้ดูแล', 100));
  em := lower(btrim(coalesce(p->>'custodianEmail', '')));
  if em <> '' and em !~ '^[^\s@,]+@[^\s@,]+\.[^\s@,]+$' then perform pc_err('อีเมลไม่ถูกต้อง: ' || em); end if;
  nx := nx || jsonb_build_object('custodianEmail', em);
  nx := nx || jsonb_build_object('targetFloat', case when btrim(coalesce(p->>'targetFloat', '')) = '' then ''
    else pc_money(p->>'targetFloat', 'วงเงินสดย่อยเป้าหมาย', true)::text end);
  select array_agg(btrim(x)) into cats from regexp_split_to_table(coalesce(p->>'categories', ''), '[,\n]') x where btrim(x) <> '';
  foreach c in array coalesce(cats, '{}') loop
    c := pc_txt(c, 'ชื่อหมวด', 100);
    if not (c = any(uniq)) then uniq := uniq || c; end if;
  end loop;
  if cardinality(uniq) = 0 then perform pc_err('ต้องมีหมวดค่าใช้จ่ายอย่างน้อย 1 หมวด'); end if;
  nx := nx || jsonb_build_object('categories', array_to_string(uniq, ','));
  nx := nx || jsonb_build_object('maxPerTxn', case when btrim(coalesce(p->>'maxPerTxn', '')) = '' then ''
    else pc_money(p->>'maxPerTxn', 'วงเงินสูงสุดต่อครั้ง', true)::text end);
  nx := nx || jsonb_build_object('lowAlert', case when btrim(coalesce(p->>'lowAlert', '')) = '' then ''
    else pc_money(p->>'lowAlert', 'ยอดเตือนเงินเหลือน้อย', true)::text end);
  nx := nx || jsonb_build_object('pettyPolicy', replace(pc_txt(p->>'pettyPolicy', 'ระเบียบการใช้เงินสดย่อย', 2000), chr(13), ''));
  for k in select jsonb_object_keys(nx) loop
    if pc_setting(k) is distinct from (nx->>k) then
      changes := changes || jsonb_build_object(k, jsonb_build_object('from', pc_setting(k), 'to', nx->>k));
      perform pc_set_setting(k, nx->>k);
    end if;
  end loop;
  if changes = '{}'::jsonb then perform pc_err('ไม่มีข้อมูลที่เปลี่ยนแปลง'); end if;
  perform pc_audit(usr, 'แก้ไขการตั้งค่า', 'Settings', '', jsonb_build_object('changes', changes));
  return pc_public_settings();
end $$;

create or replace function pc_add_category(p jsonb, usr text) returns jsonb language plpgsql as $$
declare nm text; cats text[] := pc_categories(); c text;
begin
  nm := btrim(regexp_replace(pc_req(p->>'name', 'ชื่อหมวด', 50), '[,\n]', ' ', 'g'));
  foreach c in array cats loop
    if lower(c) = lower(nm) then return jsonb_build_object('categories', to_jsonb(cats), 'name', nm, 'existed', true); end if;
  end loop;
  if cardinality(cats) >= 40 then perform pc_err('มีหมวดครบ 40 หมวดแล้ว กรุณาลบหมวดที่ไม่ใช้ในหน้าตั้งค่า'); end if;
  cats := cats || nm;
  perform pc_set_setting('categories', array_to_string(cats, ','));
  perform pc_audit(usr, 'เพิ่มหมวดค่าใช้จ่าย', 'Settings', '', jsonb_build_object('name', nm));
  return jsonb_build_object('categories', to_jsonb(cats), 'name', nm);
end $$;

-- ---------------------------------------------------------------------
-- ลบรายการ (เฉพาะผู้ดูแลระบบ / เฉพาะรอบที่ยังเปิดอยู่ / เก็บสำเนาไว้ในประวัติ)
-- ---------------------------------------------------------------------
create or replace function pc_is_admin() returns boolean language sql stable as $$
  select split_part(coalesce(auth.jwt() ->> 'email', ''), '@', 1) = any(
    string_to_array(replace(coalesce(nullif(pc_setting('adminUsers'), ''), 'admin'), ' ', ''), ',')) $$;

create or replace function pc_delete(p jsonb, usr text) returns jsonb language plpgsql as $$
declare kind text := coalesce(p->>'kind', ''); id text := btrim(coalesce(p->>'id', '')); reason text; rid text; snap jsonb; st text; label text;
begin
  -- ผู้ดูแลเงินลบได้เฉพาะ รายการเบิก / เงินเข้ากองกลาง / การนับเงิน ในรอบที่ยังเปิด (กรณีบันทึกซ้ำ/ผิด) · รายงานและรอบ เฉพาะผู้ดูแลระบบ
  if not pc_is_admin() and kind not in ('txn', 'topup', 'count') then perform pc_err('เฉพาะผู้ดูแลระบบเท่านั้นที่ลบรายการนี้ได้'); end if;
  reason := pc_req(p->>'reason', 'เหตุผลที่ลบ', 500);
  if char_length(reason) < 3 then perform pc_err('กรุณาระบุเหตุผลที่ลบให้ชัดเจน'); end if;
  if kind = 'txn' then select x."RoundId", to_jsonb(x) into rid, snap from pc_txns x where x."TxnId" = id; label := 'รายการเบิก';
  elsif kind = 'topup' then select x."RoundId", to_jsonb(x) into rid, snap from pc_topups x where x."TopupId" = id; label := 'เงินเข้ากองกลาง';
  elsif kind = 'count' then select x."RoundId", to_jsonb(x) into rid, snap from pc_counts x where x."CountId" = id; label := 'การนับเงิน';
  elsif kind = 'report' then select x."RoundId", to_jsonb(x) into rid, snap from pc_reports x where x."ReportId" = id; label := 'รายงาน';
  elsif kind = 'round' then select x."RoundId", to_jsonb(x) into rid, snap from pc_rounds x where x."RoundId" = id; label := 'รอบ';
  else perform pc_err('ประเภทรายการไม่ถูกต้อง'); end if;
  if snap is null then perform pc_err('ไม่พบรายการ ' || id); end if;
  if kind <> 'report' then
    select "Status" into st from pc_rounds where "RoundId" = rid;
    if st is distinct from 'เปิดอยู่' then perform pc_err('รายการนี้อยู่ในรอบที่ปิดแล้ว ลบไม่ได้ (เพื่อให้ตรงกับรายงานที่ส่งไปแล้ว)'); end if;
  end if;
  if kind = 'round' and (exists(select 1 from pc_txns where "RoundId" = id) or exists(select 1 from pc_topups where "RoundId" = id)
     or exists(select 1 from pc_counts where "RoundId" = id) or exists(select 1 from pc_reports where "RoundId" = id)) then
    perform pc_err('ลบรอบได้เฉพาะรอบที่ยังไม่มีรายการใด ๆ');
  end if;
  if kind = 'txn' then delete from pc_txns where "TxnId" = id;
  elsif kind = 'topup' then delete from pc_topups where "TopupId" = id;
  elsif kind = 'count' then delete from pc_counts where "CountId" = id;
  elsif kind = 'report' then delete from pc_reports where "ReportId" = id;
  else delete from pc_rounds where "RoundId" = id; end if;
  perform pc_audit(usr, 'ลบ' || label || case when pc_is_admin() then ' (ผู้ดูแลระบบ)' else ' (ผู้ดูแลเงิน)' end, label, id, jsonb_build_object('reason', reason, 'deleted', snap));
  return jsonb_build_object('deleted', id);
end $$;

-- ---------------------------------------------------------------------
-- LINE: ส่งข้อความ (ผ่าน pg_net — ส่งจริงหลังบันทึกสำเร็จเท่านั้น)
-- ---------------------------------------------------------------------
create or replace function pc_line_push(uid text, msg text) returns void language plpgsql as $$
declare tok text;
begin
  if coalesce(uid, '') !~ '^U[0-9a-f]{32}$' then return; end if;
  select v into tok from pc_secrets where k = 'line_token';
  if coalesce(tok, '') = '' then return; end if;
  begin
    perform net.http_post(
      url := 'https://api.line.me/v2/bot/message/push',
      body := jsonb_build_object('to', uid, 'messages', jsonb_build_array(jsonb_build_object('type', 'text', 'text', left(msg, 4900)))),
      headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || tok));
  exception when others then null;   -- ส่งไม่ได้ไม่เป็นไร งานหลักยังบันทึกได้
  end;
end $$;

create or replace function pc_notify_staff(msg text) returns void language plpgsql as $$
declare u text;
begin
  for u in select s."LineUid" from pc_staff s
           where s."Active" and s."LineUid" <> '' and s."StaffId" = any(string_to_array(replace(pc_setting('notifyStaff'), ' ', ''), ',')) loop
    perform pc_line_push(u, msg);
  end loop;
end $$;

-- เงินกองกลางต่ำกว่าเกณฑ์ → แจ้งคนดูแลเงินทาง LINE วันละครั้ง
create or replace function pc_check_low() returns void language plpgsql as $$
declare r pc_rounds; low numeric; bal numeric;
begin
  select * into r from pc_rounds where "Status" = 'เปิดอยู่' limit 1;
  if not found then return; end if;
  low := coalesce(nullif(pc_setting('lowAlert'), '')::numeric, 0);
  if low <= 0 then return; end if;
  bal := pc_balance(r."RoundId", null);
  if bal >= low or pc_setting('lowAlertSent') = pc_today()::text then return; end if;
  perform pc_set_setting('lowAlertSent', pc_today()::text);
  perform pc_notify_staff('⚠️ เงินกองกลางเหลือ ' || pc_fmt(bal) || ' บาท (ต่ำกว่า ' || pc_fmt(low) || ' บาท)' || chr(10) ||
    '💵 เงินสดในลิ้นชัก ' || pc_fmt(pc_balance(r."RoundId", 'เงินสด')) || ' · 📲 ในบัญชี ' || pc_fmt(pc_balance(r."RoundId", 'โอน')) || chr(10) ||
    'ควรทำรายงานขอเบิกเงินเข้ากองกลางค่ะ');
end $$;

-- แจ้งพนักงานเมื่อจ่ายเงินตามคำขอจาก LINE แล้ว
create or replace function pc_notify_paid(id text) returns void language plpgsql as $$
declare t pc_txns;
begin
  select * into t from pc_txns where "TxnId" = id;
  if not found or t."LineUid" = '' or t."PaidAmount" is null then return; end if;
  perform pc_line_push(t."LineUid",
    case when t."TxnType" = 'สำรองจ่าย (เบิกคืน)' then '✅ คืนเงินแล้ว ' else '✅ จ่ายเงินทดรองแล้ว ' end || pc_fmt(t."PaidAmount") || ' บาท (' || pc_ch(t."PayChannel") || ')' || chr(10) ||
    t."TxnId" || ' — ' || t."Description" ||
    case when t."TxnType" = 'สำรองจ่าย (เบิกคืน)' then '' else chr(10) || '📌 ซื้อของแล้ว อย่าลืมเอาบิลตัวจริง + เงินทอน มาเคลียร์กับผู้ดูแลเงินนะคะ' end);
end $$;

-- ---------------------------------------------------------------------
-- จัดการพนักงาน / ตั้งค่า LINE (ผู้ดูแลระบบ)
-- ---------------------------------------------------------------------
create or replace function pc_staff_act(action text, p jsonb, usr text) returns jsonb language plpgsql as $$
declare id text; n int; nm text;
begin
  if not pc_is_admin() then perform pc_err('เฉพาะผู้ดูแลระบบเท่านั้น'); end if;
  if action = 'saveLine' then
    perform pc_set_setting('liffId', pc_txt(p->>'liffId', 'LIFF ID', 100));
    perform pc_set_setting('notifyStaff', pc_txt(p->>'notifyStaff', 'ผู้รับแจ้งเตือน', 500));
    perform pc_audit(usr, 'ตั้งค่า LINE', 'Settings', '', jsonb_build_object('liffId', p->>'liffId', 'notifyStaff', p->>'notifyStaff'));
  elsif action = 'addStaff' then
    nm := pc_req(p->>'name', 'ชื่อพนักงาน', 100);
    select coalesce(max(nullif(regexp_replace("StaffId", '\D', '', 'g'), '')::int), 0) + 1 into n from pc_staff;
    id := 'S' || lpad(n::text, 3, '0');
    insert into pc_staff("StaffId", "Name", "Nick", "Dept") values (id, nm, pc_txt(p->>'nick', 'ชื่อเล่น', 50), pc_txt(p->>'dept', 'แผนก', 100));
    perform pc_audit(usr, 'เพิ่มพนักงาน', 'Staff', id, jsonb_build_object('name', nm));
  elsif action = 'unbindStaff' then
    update pc_staff set "LineUid" = '', "LineName" = '', "BoundAt" = '' where "StaffId" = btrim(coalesce(p->>'staffId', ''));
    if not found then perform pc_err('ไม่พบพนักงาน'); end if;
    perform pc_audit(usr, 'ยกเลิกการผูก LINE', 'Staff', p->>'staffId', '{}'::jsonb);
  elsif action = 'setStaffActive' then
    update pc_staff set "Active" = pc_bool(p->>'active') where "StaffId" = btrim(coalesce(p->>'staffId', ''));
    if not found then perform pc_err('ไม่พบพนักงาน'); end if;
  end if;
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------
-- หน้าขอเบิกเงินผ่าน LINE (พนักงาน — ไม่ต้องล็อกอิน ระบุตัวด้วย LINE)
-- ---------------------------------------------------------------------
create or replace function pc_line_api(action text, payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  p jsonb := coalesce(payload, '{}'); uid text := btrim(coalesce(p->>'uid', '')); me pc_staff; st pc_staff;
  reimb boolean; amt numeric; mx numeric; res jsonb; who text; n int; t pc_txns; p2 jsonb; note text;
begin
  if action = 'config' then
    return jsonb_build_object('liffId', pc_setting('liffId'), 'companyName', pc_setting('companyName'));
  end if;
  if uid !~ '^U[0-9a-f]{32}$' then perform pc_err('ไม่พบบัญชี LINE — กรุณาเปิดจากเมนูใน LINE OA'); end if;
  perform pg_advisory_xact_lock(7311001);
  select * into me from pc_staff where "LineUid" = uid and "Active" limit 1;

  if action = 'register' then
    if me."StaffId" is not null then perform pc_err('บัญชี LINE นี้ลงทะเบียนเป็น ' || me."Name" || ' แล้ว'); end if;
    select * into st from pc_staff where "StaffId" = btrim(coalesce(p->>'staffId', '')) and "Active" for update;
    if not found then perform pc_err('ไม่พบชื่อพนักงาน'); end if;
    if st."LineUid" <> '' then perform pc_err('ชื่อนี้ผูกกับ LINE อื่นแล้ว — แจ้งผู้ดูแลระบบให้ยกเลิกการผูกก่อน'); end if;
    update pc_staff set "LineUid" = uid, "LineName" = pc_txt(p->>'lineName', 'ชื่อ LINE', 100), "BoundAt" = pc_now() where "StaffId" = st."StaffId";
    perform pc_audit('LINE:' || st."Name", 'ผูก LINE กับพนักงาน', 'Staff', st."StaffId", jsonb_build_object('lineName', p->>'lineName'));
    select * into me from pc_staff where "StaffId" = st."StaffId";
    action := 'init';
  end if;

  if action = 'request' then
    if me."StaffId" is null then perform pc_err('ยังไม่ได้เลือกชื่อ กรุณาเปิดหน้านี้ใหม่'); end if;
    if not exists(select 1 from pc_rounds where "Status" = 'เปิดอยู่') then perform pc_err('ตอนนี้ระบบเงินสดย่อยยังไม่เปิดรอบ กรุณาติดต่อผู้ดูแลเงิน'); end if;
    select count(*) into n from pc_txns where "LineUid" = uid and left("CreatedAt", 10) = pc_today()::text;
    if n >= 20 then perform pc_err('วันนี้ส่งคำขอครบ 20 รายการแล้ว กรุณาติดต่อผู้ดูแลเงิน'); end if;
    perform pc_dup(p->>'clientRequestId');
    reimb := (p->>'txnType') = 'reimburse';
    amt := pc_money(p->>'amount', 'จำนวนเงิน');
    mx := coalesce(nullif(pc_setting('maxPerTxn'), '')::numeric, 0);
    if mx > 0 and amt > mx then
      perform pc_err('ยอด ' || pc_fmt(amt) || ' บาท เกินวงเงินต่อครั้ง (' || pc_fmt(mx) || ' บาท) — ยอดใหญ่ต้องทำใบตั้งเบิกส่งเจ้านายอนุมัติ กรุณาติดต่อผู้ดูแลเงิน');
    end if;
    who := me."Name" || case when me."Nick" <> '' then ' (' || me."Nick" || ')' else '' end;
    note := pc_txt(p->>'note', 'หมายเหตุ', 300);
    if reimb then note := btrim('ขอคืนเป็น: ' || pc_ch(p->>'payChannel') || case when note <> '' then ' · ' || note else '' end); end if;
    p2 := jsonb_build_object('txnType', case when reimb then 'reimburse' else 'advance' end,
      'requestDate', case when reimb then p->>'billDate' else pc_today()::text end,
      'requester', who, 'description', p->>'description', 'category', p->>'category', 'requestedAmount', amt::text,
      'note', note, 'docStatus', 'อื่น ๆ', 'docOther', 'รอรับบิลตัวจริง', 'source', 'line', 'lineUid', uid, 'payNow', false);
    res := pc_create_txn(p2, 'LINE:' || me."Name");
    perform pc_notify_staff('📲 คำขอ' || case when reimb then 'เบิกเงินคืน (จ่ายไปก่อน)' else 'เบิกเงินทดรอง' end || ' ' || (res->>'txnId') || chr(10) ||
      who || ' — ' || btrim(p->>'description') || chr(10) || '💰 ' || pc_fmt(amt) || ' บาท' ||
      case when reimb then ' (ขอคืนเป็น' || pc_ch(p->>'payChannel') || ')' else '' end || chr(10) || 'เปิดระบบเงินสดย่อยเพื่อจ่ายเงินได้เลยค่ะ');
    action := 'init';
  elsif action = 'cancel' then
    select * into t from pc_txns where "TxnId" = btrim(coalesce(p->>'txnId', '')) and "LineUid" = uid;
    if not found then perform pc_err('ไม่พบคำขอ'); end if;
    if t."Status" <> 'รอจ่ายเงิน' then perform pc_err('ยกเลิกได้เฉพาะคำขอที่ยังไม่ได้รับเงิน — ติดต่อผู้ดูแลเงิน'); end if;
    perform pc_cancel_txn(jsonb_build_object('txnId', t."TxnId", 'reason', 'พนักงานยกเลิกคำขอเองผ่าน LINE'), 'LINE:' || me."Name");
    perform pc_notify_staff('🚫 ' || t."Requester" || ' ยกเลิกคำขอ ' || t."TxnId" || ' (' || t."Description" || ' ' || pc_fmt(t."RequestedAmount") || ' บาท)');
    action := 'init';
  end if;

  if action = 'init' then
    return jsonb_build_object(
      'me', case when me."StaffId" is null then null else jsonb_build_object('id', me."StaffId", 'name', me."Name", 'nick', me."Nick", 'dept', me."Dept") end,
      'staff', case when me."StaffId" is null then coalesce((select jsonb_agg(jsonb_build_object('id', "StaffId", 'name', "Name", 'nick', "Nick", 'dept', "Dept") order by "Name")
                 from pc_staff where "Active" and "LineUid" = ''), '[]'::jsonb) else '[]'::jsonb end,
      'categories', to_jsonb(pc_categories()), 'maxPerTxn', pc_setting('maxPerTxn'), 'policy', pc_setting('pettyPolicy'),
      'companyName', pc_setting('companyName'), 'today', pc_today(),
      'open', exists(select 1 from pc_rounds where "Status" = 'เปิดอยู่'),
      'txnId', res->>'txnId',
      'requests', coalesce((select jsonb_agg(x order by x->>'TxnId' desc) from (
         select jsonb_build_object('TxnId', "TxnId", 'TxnType', "TxnType", 'RequestDate', "RequestDate", 'Description', "Description",
           'Category', "Category", 'RequestedAmount', "RequestedAmount", 'Status', "Status", 'PaidAmount', "PaidAmount", 'PaidDate', "PaidDate",
           'PayChannel', "PayChannel", 'ChangeReturned', "ChangeReturned", 'ActualAmount', "ActualAmount") x
         from pc_txns where "LineUid" = uid order by "TxnId" desc limit 30) q), '[]'::jsonb));
  end if;
  perform pc_err('ไม่รู้จักคำสั่ง ' || coalesce(action, ''));
end $$;

-- ---------------------------------------------------------------------
-- เงินรอจ่าย
-- ---------------------------------------------------------------------
-- รับเงินมาถือไว้
create or replace function pc_hold_add(p jsonb, usr text) returns jsonb language plpgsql as $$
declare id text; src text; det text; h pc_holds;
begin
  src := coalesce(nullif(btrim(p->>'source'), ''), 'ถอนจากธนาคาร');
  if src not in ('ถอนจากธนาคาร', 'เจ้านายให้มา', 'อื่น ๆ') then perform pc_err('กรุณาเลือกว่าเงินมาจากไหน'); end if;
  det := pc_txt(p->>'sourceDetail', 'รายละเอียดที่มาของเงิน', 200);
  if src = 'อื่น ๆ' and char_length(det) < 2 then perform pc_err('กรุณาบอกว่าได้เงินมาจากไหน'); end if;
  id := pc_next_id('H', 4, 'pc_holds', 'HoldId');
  insert into pc_holds("HoldId", "Purpose", "PayTo", "Source", "SourceDetail", "Amount", "ReceivedDate", "Holder", "Note", "Status", "CreatedAt", "CreatedBy")
  values (id, pc_req(p->>'purpose', 'ว่าเป็นเงินค่าอะไร', 200), pc_txt(p->>'payTo', 'จ่ายให้ใคร', 200), src, det,
          pc_money(p->>'amount', 'จำนวนเงิน'), pc_date(p->>'receivedDate', 'วันที่ได้เงิน'),
          pc_txt(p->>'holder', 'ผู้ถือเงิน', 100), pc_txt(p->>'note', 'หมายเหตุ', 500), 'รอจ่าย', pc_now(), usr)
  returning * into h;
  perform pc_audit(usr, 'รับเงินรอจ่าย', 'Hold', id, to_jsonb(h));
  return to_jsonb(h);
end $$;

-- จ่ายออกไปแล้ว (ต้องมีเลขที่ใบเสร็จ/ใบรับเงิน)
create or replace function pc_hold_pay(p jsonb, usr text) returns jsonb language plpgsql as $$
declare h pc_holds; d date;
begin
  select * into h from pc_holds where "HoldId" = btrim(coalesce(p->>'holdId', '')) for update;
  if not found then perform pc_err('ไม่พบรายการเงินรอจ่ายนี้ — รีเฟรชแล้วลองใหม่'); end if;
  if h."Status" <> 'รอจ่าย' then perform pc_err(case when h."Status" = 'ยกเลิก' then 'รายการนี้ถูกยกเลิกแล้ว' else 'รายการนี้บันทึกจ่ายไปแล้ว' end); end if;
  d := pc_date(p->>'paidDate', 'วันที่จ่าย');
  if d < h."ReceivedDate" then perform pc_err('วันที่จ่ายต้องไม่ก่อนวันที่ได้เงิน (' || pc_th(h."ReceivedDate") || ')'); end if;
  update pc_holds set "Status" = 'จ่ายแล้ว', "PaidDate" = d,
    "PaidTo" = pc_req(p->>'paidTo', 'ว่าจ่ายให้ใคร', 200),
    "ReceiptNo" = pc_req(p->>'receiptNo', 'เลขที่ใบเสร็จ / ใบรับเงิน', 100),
    "PaidNote" = pc_txt(p->>'note', 'หมายเหตุ', 500), "PaidAt" = pc_now(), "PaidBy" = usr
  where "HoldId" = h."HoldId" returning * into h;
  perform pc_audit(usr, 'จ่ายเงินรอจ่ายแล้ว', 'Hold', h."HoldId", to_jsonb(h));
  return to_jsonb(h);
end $$;

-- ยกเลิก (บันทึกผิด) ได้เฉพาะที่ยังรอจ่าย · ผู้ดูแลระบบย้อนรายการที่จ่ายแล้วกลับเป็นรอจ่ายได้
create or replace function pc_hold_cancel(p jsonb, usr text) returns jsonb language plpgsql as $$
declare h pc_holds; reason text;
begin
  select * into h from pc_holds where "HoldId" = btrim(coalesce(p->>'holdId', '')) for update;
  if not found then perform pc_err('ไม่พบรายการเงินรอจ่ายนี้'); end if;
  reason := pc_req(p->>'reason', 'เหตุผล', 500);
  if char_length(reason) < 3 then perform pc_err('กรุณาระบุเหตุผลให้ชัดเจน'); end if;
  if coalesce(p->>'mode', '') = 'unpay' then
    if not pc_is_admin() then perform pc_err('เฉพาะผู้ดูแลระบบเท่านั้นที่ย้อนรายการที่จ่ายแล้วได้'); end if;
    if h."Status" <> 'จ่ายแล้ว' then perform pc_err('รายการนี้ยังไม่ได้จ่าย'); end if;
    update pc_holds set "Status" = 'รอจ่าย', "PaidDate" = null, "PaidTo" = '', "ReceiptNo" = '', "PaidNote" = '', "PaidAt" = '', "PaidBy" = ''
    where "HoldId" = h."HoldId";
    perform pc_audit(usr, 'ย้อนเงินรอจ่ายกลับเป็นรอจ่าย', 'Hold', h."HoldId", jsonb_build_object('reason', reason, 'before', to_jsonb(h)));
  else
    if h."Status" <> 'รอจ่าย' then perform pc_err('ยกเลิกได้เฉพาะรายการที่ยังรอจ่าย'); end if;
    update pc_holds set "Status" = 'ยกเลิก', "CancelReason" = reason where "HoldId" = h."HoldId";
    perform pc_audit(usr, 'ยกเลิกเงินรอจ่าย', 'Hold', h."HoldId", jsonb_build_object('reason', reason, 'before', to_jsonb(h)));
  end if;
  return jsonb_build_object('holdId', h."HoldId");
end $$;

-- แก้ไขรายการเงินรอจ่าย (ทั้งที่ยังรอจ่าย และที่จ่ายแล้ว) · ยกเลิกแล้วแก้ไม่ได้ · เก็บค่าก่อนแก้ไว้ในประวัติ
create or replace function pc_hold_edit(p jsonb, usr text) returns jsonb language plpgsql as $$
declare h pc_holds; n pc_holds; src text; det text;
begin
  select * into h from pc_holds where "HoldId" = btrim(coalesce(p->>'holdId', '')) for update;
  if not found then perform pc_err('ไม่พบรายการเงินรอจ่ายนี้ — รีเฟรชแล้วลองใหม่'); end if;
  if h."Status" = 'ยกเลิก' then perform pc_err('รายการนี้ถูกยกเลิกแล้ว แก้ไขไม่ได้'); end if;
  src := coalesce(nullif(btrim(p->>'source'), ''), 'ถอนจากธนาคาร');
  if src not in ('ถอนจากธนาคาร', 'เจ้านายให้มา', 'อื่น ๆ') then perform pc_err('กรุณาเลือกว่าเงินมาจากไหน'); end if;
  det := pc_txt(p->>'sourceDetail', 'รายละเอียดที่มาของเงิน', 200);
  if src = 'อื่น ๆ' and char_length(det) < 2 then perform pc_err('กรุณาบอกว่าได้เงินมาจากไหน'); end if;
  n := h;
  n."Purpose" := pc_req(p->>'purpose', 'ว่าเป็นเงินค่าอะไร', 200);
  n."PayTo" := pc_txt(p->>'payTo', 'จ่ายให้ใคร', 200);
  n."Source" := src; n."SourceDetail" := det;
  n."Amount" := pc_money(p->>'amount', 'จำนวนเงิน');
  n."ReceivedDate" := pc_date(p->>'receivedDate', 'วันที่ได้เงิน');
  n."Holder" := pc_txt(p->>'holder', 'ผู้ถือเงิน', 100);
  n."Note" := pc_txt(p->>'note', 'หมายเหตุ', 500);
  if h."Status" = 'จ่ายแล้ว' then
    n."PaidDate" := pc_date(p->>'paidDate', 'วันที่จ่าย');
    if n."PaidDate" < n."ReceivedDate" then perform pc_err('วันที่จ่ายต้องไม่ก่อนวันที่ได้เงิน'); end if;
    n."PaidTo" := pc_req(p->>'paidTo', 'ว่าจ่ายให้ใคร', 200);
    n."ReceiptNo" := pc_req(p->>'receiptNo', 'เลขที่ใบเสร็จ / ใบรับเงิน', 100);
    n."PaidNote" := pc_txt(p->>'paidNote', 'หมายเหตุตอนจ่าย', 500);
  end if;
  update pc_holds set "Purpose" = n."Purpose", "PayTo" = n."PayTo", "Source" = n."Source", "SourceDetail" = n."SourceDetail",
    "Amount" = n."Amount", "ReceivedDate" = n."ReceivedDate", "Holder" = n."Holder", "Note" = n."Note",
    "PaidDate" = n."PaidDate", "PaidTo" = n."PaidTo", "ReceiptNo" = n."ReceiptNo", "PaidNote" = n."PaidNote"
  where "HoldId" = h."HoldId" returning * into n;
  perform pc_audit(usr, 'แก้ไขเงินรอจ่าย', 'Hold', h."HoldId", jsonb_build_object('before', to_jsonb(h), 'after', to_jsonb(n)));
  return to_jsonb(n);
end $$;

-- ---------------------------------------------------------------------
-- จุดเรียกเดียวจากหน้าเว็บ: pc_api(action, payload)
-- ---------------------------------------------------------------------
create or replace function pc_api(action text, payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare usr text; p jsonb := coalesce(payload, '{}'); res jsonb;
begin
  usr := pc_user();
  perform pg_advisory_xact_lock(7311001);   -- ทำทีละรายการ กันตัวเลขชนกัน
  perform pc_dup(p->>'clientRequestId');
  res := case action
    when 'createTransaction' then pc_create_txn(p, usr)
    when 'payTransaction' then pc_pay_txn(p, usr)
    when 'recordBill' then pc_record_bill(p, usr)
    when 'closeTransaction' then pc_close_txn(p, usr)
    when 'cancelTransaction' then pc_cancel_txn(p, usr)
    when 'updateTransaction' then pc_update_txn(p, usr)
    when 'openRound' then pc_open_round_act(p, usr)
    when 'addTopup' then pc_add_topup(p, usr)
    when 'addCashCount' then pc_add_count(p, usr)
    when 'closeRound' then pc_close_round_act(p, usr)
    when 'createReport' then pc_create_report(p, usr)
    when 'saveSettings' then pc_save_settings(p, usr)
    when 'addCategory' then pc_add_category(p, usr)
    when 'deleteRecord' then pc_delete(p, usr)
    when 'saveLine' then pc_staff_act(action, p, usr)
    when 'addStaff' then pc_staff_act(action, p, usr)
    when 'unbindStaff' then pc_staff_act(action, p, usr)
    when 'setStaffActive' then pc_staff_act(action, p, usr)
    when 'holdAdd' then pc_hold_add(p, usr)
    when 'holdPay' then pc_hold_pay(p, usr)
    when 'holdCancel' then pc_hold_cancel(p, usr)
    when 'holdEdit' then pc_hold_edit(p, usr)
    else null end;
  if res is null then perform pc_err('ไม่รู้จักคำสั่ง ' || coalesce(action, '')); end if;
  if action = 'payTransaction' then perform pc_notify_paid(p->>'txnId'); end if;
  perform pc_check_low();
  return res;
end $$;

-- เรียกได้เฉพาะผู้ที่ล็อกอิน / ฟังก์ชันย่อยเรียกตรงไม่ได้
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname like 'pc\_%' loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;
grant execute on function pc_api(text, jsonb) to authenticated;
grant execute on function pc_line_api(text, jsonb) to anon, authenticated;

-- ===== เงินรอจ่าย: จ่ายหลายครั้ง + เงินเหลือเข้ากองกลาง (เหมือน update-hold-split.sql) =====
-- =====================================================================
-- อัปเดต: เงินรอจ่าย — จ่ายได้หลายครั้ง (แต่ละครั้งมีใบเสร็จของตัวเอง) + เงินเหลือเข้ากองกลาง
-- เช่น รับมา 28,000 → จ่ายค่าเช่า 20,000 + จ่าย 6,150 → เหลือ 1,850 เข้ากองกลาง
-- รันใน Supabase → SQL Editor (รันซ้ำได้ ไม่เสียข้อมูล) · ต้องรัน update-holds.sql มาก่อนแล้ว
-- =====================================================================

create table if not exists pc_hold_pays (
  "PayId" text primary key,
  "HoldId" text not null references pc_holds("HoldId"),
  "Kind" text not null default 'จ่าย',          -- จ่าย / เข้ากองกลาง
  "PaidDate" date not null,
  "Amount" numeric(14,2) not null,
  "PaidFor" text not null default '',          -- จ่ายเป็นค่าอะไร
  "PaidTo" text not null default '',
  "ReceiptNo" text not null default '',
  "Note" text not null default '',
  "TopupId" text not null default '',          -- กรณีเข้ากองกลาง: เลขที่เงินเข้ากองกลาง (T-xxxx)
  "CreatedAt" text not null default '',
  "CreatedBy" text not null default ''
);
alter table pc_hold_pays enable row level security;
revoke all on pc_hold_pays from anon, authenticated;
grant select on pc_hold_pays to authenticated;
drop policy if exists pc_read on pc_hold_pays;
create policy pc_read on pc_hold_pays for select to authenticated using (true);

-- ย้ายรายการที่บันทึกจ่ายไปแล้วแบบเดิม (จ่ายครั้งเดียวเต็มยอด) มาเป็นรายการจ่าย 1 ครั้ง
do $$
declare h record;
begin
  for h in select * from pc_holds x where x."Status" = 'จ่ายแล้ว' and not exists(select 1 from pc_hold_pays y where y."HoldId" = x."HoldId") order by x."HoldId" loop
    insert into pc_hold_pays("PayId", "HoldId", "Kind", "PaidDate", "Amount", "PaidFor", "PaidTo", "ReceiptNo", "Note", "CreatedAt", "CreatedBy")
    values (pc_next_id('HP', 4, 'pc_hold_pays', 'PayId'), h."HoldId", 'จ่าย', coalesce(h."PaidDate", h."ReceivedDate"), h."Amount", h."Purpose",
            h."PaidTo", h."ReceiptNo", h."PaidNote", coalesce(nullif(h."PaidAt", ''), pc_now()), coalesce(nullif(h."PaidBy", ''), 'ย้ายข้อมูล'));
  end loop;
end $$;

-- ยอดที่ใช้ไปแล้ว (จ่าย + เข้ากองกลาง)
create or replace function pc_hold_used(hid text) returns numeric language sql stable as $$
  select coalesce(sum("Amount"), 0) from pc_hold_pays where "HoldId" = hid
$$;

-- อัปเดตสถานะ: เหลือ 0 = จ่ายครบแล้ว · ยังเหลือ = รอจ่าย · ช่องจ่ายล่าสุดเก็บไว้ดูง่าย
create or replace function pc_hold_sync(hid text) returns void language plpgsql as $$
declare last pc_hold_pays;
begin
  select * into last from pc_hold_pays where "HoldId" = hid and "Kind" = 'จ่าย' order by "PaidDate" desc, "PayId" desc limit 1;
  update pc_holds h set
    "Status" = case when h."Status" = 'ยกเลิก' then 'ยกเลิก' when h."Amount" - pc_hold_used(hid) <= 0 then 'จ่ายแล้ว' else 'รอจ่าย' end,
    "PaidDate" = last."PaidDate", "PaidTo" = coalesce(last."PaidTo", ''), "ReceiptNo" = coalesce(last."ReceiptNo", ''), "PaidNote" = ''
  where h."HoldId" = hid;
end $$;

create or replace function pc_hold_get(hid text) returns pc_holds language plpgsql as $$
declare h pc_holds;
begin
  select * into h from pc_holds where "HoldId" = btrim(coalesce(hid, '')) for update;
  if not found then perform pc_err('ไม่พบรายการเงินรอจ่ายนี้ — รีเฟรชแล้วลองใหม่'); end if;
  if h."Status" = 'ยกเลิก' then perform pc_err('รายการนี้ถูกยกเลิกแล้ว'); end if;
  return h;
end $$;

-- เอาเงินเหลือเข้ากองกลาง (สร้างรายการ "เบิกเงินเข้ากองกลาง" ในรอบที่เปิดอยู่ให้อัตโนมัติ)
create or replace function pc_hold_fund_do(h pc_holds, amt numeric, d date, usr text) returns text language plpgsql as $$
declare tid text; pid text;
begin
  tid := pc_add_topup(jsonb_build_object('topupDate', d::text, 'amount', amt::text, 'channel', 'เงินสด', 'source', 'อื่น ๆ',
           'sourceDetail', 'เงินเหลือจากเงินรอจ่าย ' || h."HoldId" || ' ' || h."Purpose", 'note', ''), usr)->>'topupId';
  pid := pc_next_id('HP', 4, 'pc_hold_pays', 'PayId');
  insert into pc_hold_pays("PayId", "HoldId", "Kind", "PaidDate", "Amount", "PaidFor", "PaidTo", "TopupId", "CreatedAt", "CreatedBy")
  values (pid, h."HoldId", 'เข้ากองกลาง', d, amt, 'เงินเหลือ เข้ากองกลาง', 'เงินกองกลาง', tid, pc_now(), usr);
  perform pc_audit(usr, 'เงินรอจ่ายเหลือ เข้ากองกลาง', 'Hold', h."HoldId", jsonb_build_object('PayId', pid, 'TopupId', tid, 'Amount', amt));
  return tid;
end $$;

-- จ่ายออกไป 1 ครั้ง (จ่ายบางส่วนได้) · rest='fund' = ส่วนที่เหลือเข้ากองกลางเลย
create or replace function pc_hold_pay(p jsonb, usr text) returns jsonb language plpgsql as $$
declare h pc_holds; d date; amt numeric; remain numeric; pid text; tid text := '';
begin
  h := pc_hold_get(p->>'holdId');
  remain := h."Amount" - pc_hold_used(h."HoldId");
  if remain <= 0 then perform pc_err('รายการนี้จ่ายครบแล้ว'); end if;
  d := pc_date(p->>'paidDate', 'วันที่จ่าย');
  if d < h."ReceivedDate" then perform pc_err('วันที่จ่ายต้องไม่ก่อนวันที่ได้เงิน (' || pc_th(h."ReceivedDate") || ')'); end if;
  amt := case when coalesce(btrim(p->>'amount'), '') = '' then remain else pc_money(p->>'amount', 'จำนวนเงินที่จ่าย') end;
  if amt <= 0 then perform pc_err('จำนวนเงินที่จ่ายต้องมากกว่า 0'); end if;
  if amt > remain then perform pc_err('จ่ายเกินเงินที่ถืออยู่ (เหลือ ' || to_char(remain, 'FM999,999,990.00') || ' บาท)'); end if;
  pid := pc_next_id('HP', 4, 'pc_hold_pays', 'PayId');
  insert into pc_hold_pays("PayId", "HoldId", "Kind", "PaidDate", "Amount", "PaidFor", "PaidTo", "ReceiptNo", "Note", "CreatedAt", "CreatedBy")
  values (pid, h."HoldId", 'จ่าย', d, amt, coalesce(nullif(pc_txt(p->>'paidFor', 'จ่ายเป็นค่าอะไร', 200), ''), h."Purpose"),
          pc_req(p->>'paidTo', 'ว่าจ่ายให้ใคร', 200), pc_req(p->>'receiptNo', 'เลขที่ใบเสร็จ / ใบรับเงิน', 100), pc_txt(p->>'note', 'หมายเหตุ', 500), pc_now(), usr);
  perform pc_audit(usr, 'จ่ายเงินรอจ่าย', 'Hold', h."HoldId", jsonb_build_object('PayId', pid, 'Amount', amt, 'PaidTo', p->>'paidTo', 'ReceiptNo', p->>'receiptNo'));
  if coalesce(p->>'rest', '') = 'fund' and remain - amt > 0 then tid := pc_hold_fund_do(h, remain - amt, d, usr); end if;
  perform pc_hold_sync(h."HoldId");
  select * into h from pc_holds where "HoldId" = h."HoldId";
  return jsonb_build_object('payId', pid, 'topupId', tid, 'hold', to_jsonb(h));
end $$;

-- เงินที่เหลือทั้งหมด เข้ากองกลาง
create or replace function pc_hold_fund(p jsonb, usr text) returns jsonb language plpgsql as $$
declare h pc_holds; d date; remain numeric; tid text;
begin
  h := pc_hold_get(p->>'holdId');
  remain := h."Amount" - pc_hold_used(h."HoldId");
  if remain <= 0 then perform pc_err('ไม่มีเงินเหลือแล้ว'); end if;
  d := pc_date(p->>'date', 'วันที่');
  if d < h."ReceivedDate" then perform pc_err('วันที่ต้องไม่ก่อนวันที่ได้เงิน'); end if;
  tid := pc_hold_fund_do(h, remain, d, usr);
  perform pc_hold_sync(h."HoldId");
  return jsonb_build_object('topupId', tid, 'amount', remain);
end $$;

-- แก้ไขการจ่าย 1 ครั้ง (เฉพาะแบบ "จ่าย" — แบบเข้ากองกลางให้ลบแล้วทำใหม่)
create or replace function pc_hold_pay_edit(p jsonb, usr text) returns jsonb language plpgsql as $$
declare x pc_hold_pays; n pc_hold_pays; h pc_holds; remain numeric;
begin
  select * into x from pc_hold_pays where "PayId" = btrim(coalesce(p->>'payId', '')) for update;
  if not found then perform pc_err('ไม่พบรายการจ่ายนี้ — รีเฟรชแล้วลองใหม่'); end if;
  if x."Kind" <> 'จ่าย' then perform pc_err('รายการเข้ากองกลางแก้ไม่ได้ ให้ลบแล้วทำใหม่'); end if;
  h := pc_hold_get(x."HoldId");
  remain := h."Amount" - pc_hold_used(h."HoldId") + x."Amount";
  n := x;
  n."Amount" := pc_money(p->>'amount', 'จำนวนเงินที่จ่าย');
  if n."Amount" <= 0 then perform pc_err('จำนวนเงินที่จ่ายต้องมากกว่า 0'); end if;
  if n."Amount" > remain then perform pc_err('จ่ายเกินเงินที่ถือ (จ่ายได้ไม่เกิน ' || to_char(remain, 'FM999,999,990.00') || ' บาท)'); end if;
  n."PaidDate" := pc_date(p->>'paidDate', 'วันที่จ่าย');
  if n."PaidDate" < h."ReceivedDate" then perform pc_err('วันที่จ่ายต้องไม่ก่อนวันที่ได้เงิน'); end if;
  n."PaidFor" := coalesce(nullif(pc_txt(p->>'paidFor', 'จ่ายเป็นค่าอะไร', 200), ''), h."Purpose");
  n."PaidTo" := pc_req(p->>'paidTo', 'ว่าจ่ายให้ใคร', 200);
  n."ReceiptNo" := pc_req(p->>'receiptNo', 'เลขที่ใบเสร็จ / ใบรับเงิน', 100);
  n."Note" := pc_txt(p->>'note', 'หมายเหตุ', 500);
  update pc_hold_pays set "Amount" = n."Amount", "PaidDate" = n."PaidDate", "PaidFor" = n."PaidFor", "PaidTo" = n."PaidTo",
    "ReceiptNo" = n."ReceiptNo", "Note" = n."Note" where "PayId" = x."PayId" returning * into n;
  perform pc_audit(usr, 'แก้ไขการจ่ายเงินรอจ่าย', 'Hold', h."HoldId", jsonb_build_object('before', to_jsonb(x), 'after', to_jsonb(n)));
  perform pc_hold_sync(h."HoldId");
  return to_jsonb(n);
end $$;

-- ลบการจ่าย 1 ครั้ง (บันทึกผิด) · ถ้าเป็นเงินเข้ากองกลาง จะลบรายการเงินเข้ากองกลางคู่กันให้ด้วย (รอบต้องยังเปิด)
create or replace function pc_hold_pay_del(p jsonb, usr text) returns jsonb language plpgsql as $$
declare x pc_hold_pays; reason text; t pc_topups;
begin
  select * into x from pc_hold_pays where "PayId" = btrim(coalesce(p->>'payId', '')) for update;
  if not found then perform pc_err('ไม่พบรายการจ่ายนี้ — รีเฟรชแล้วลองใหม่'); end if;
  reason := pc_req(p->>'reason', 'เหตุผล', 500);
  if char_length(reason) < 3 then perform pc_err('กรุณาระบุเหตุผลให้ชัดเจน'); end if;
  if x."Kind" = 'เข้ากองกลาง' and x."TopupId" <> '' then
    select * into t from pc_topups where "TopupId" = x."TopupId";
    if found then
      if not exists(select 1 from pc_rounds where "RoundId" = t."RoundId" and "Status" = 'เปิดอยู่') then
        perform pc_err('เงินเข้ากองกลาง ' || t."TopupId" || ' อยู่ในรอบที่ปิดแล้ว ลบไม่ได้');
      end if;
      delete from pc_topups where "TopupId" = t."TopupId";
      perform pc_audit(usr, 'ลบเงินเข้ากองกลาง', 'Topup', t."TopupId", jsonb_build_object('reason', 'ลบพร้อมรายการเงินรอจ่าย ' || x."PayId" || ': ' || reason, 'snapshot', to_jsonb(t)));
    end if;
  end if;
  delete from pc_hold_pays where "PayId" = x."PayId";
  perform pc_audit(usr, 'ลบการจ่ายเงินรอจ่าย', 'Hold', x."HoldId", jsonb_build_object('reason', reason, 'snapshot', to_jsonb(x)));
  perform pc_hold_sync(x."HoldId");
  return jsonb_build_object('payId', x."PayId", 'holdId', x."HoldId");
end $$;

-- ถ้ามีคนลบ "เงินเข้ากองกลาง" ที่มาจากเงินรอจ่าย ในหน้ารอบเงิน → เอารายการคู่กันออก ยอดเงินรอจ่ายกลับมาถูกต้อง
create or replace function pc_hold_unlink_topup(tid text) returns void language plpgsql as $$
declare x pc_hold_pays;
begin
  for x in select * from pc_hold_pays where "Kind" = 'เข้ากองกลาง' and "TopupId" = tid and not exists(select 1 from pc_topups where "TopupId" = tid) loop
    delete from pc_hold_pays where "PayId" = x."PayId";
    perform pc_hold_sync(x."HoldId");
  end loop;
end $$;

-- แก้ไขข้อมูลตอนรับเงิน (การจ่ายแต่ละครั้งแก้ที่รายการจ่าย)
create or replace function pc_hold_edit(p jsonb, usr text) returns jsonb language plpgsql as $$
declare h pc_holds; n pc_holds; src text; det text; used numeric;
begin
  h := pc_hold_get(p->>'holdId');
  src := coalesce(nullif(btrim(p->>'source'), ''), 'ถอนจากธนาคาร');
  if src not in ('ถอนจากธนาคาร', 'เจ้านายให้มา', 'อื่น ๆ') then perform pc_err('กรุณาเลือกว่าเงินมาจากไหน'); end if;
  det := pc_txt(p->>'sourceDetail', 'รายละเอียดที่มาของเงิน', 200);
  if src = 'อื่น ๆ' and char_length(det) < 2 then perform pc_err('กรุณาบอกว่าได้เงินมาจากไหน'); end if;
  used := pc_hold_used(h."HoldId");
  n := h;
  n."Purpose" := pc_req(p->>'purpose', 'ว่าเป็นเงินค่าอะไร', 200);
  n."PayTo" := pc_txt(p->>'payTo', 'จ่ายให้ใคร', 200);
  n."Source" := src; n."SourceDetail" := det;
  n."Amount" := pc_money(p->>'amount', 'จำนวนเงิน');
  if n."Amount" < used then perform pc_err('จำนวนเงินต้องไม่น้อยกว่าที่จ่ายไปแล้ว (' || to_char(used, 'FM999,999,990.00') || ' บาท)'); end if;
  n."ReceivedDate" := pc_date(p->>'receivedDate', 'วันที่ได้เงิน');
  if exists(select 1 from pc_hold_pays where "HoldId" = h."HoldId" and "PaidDate" < n."ReceivedDate") then
    perform pc_err('วันที่ได้เงินต้องไม่หลังวันที่จ่ายที่บันทึกไว้แล้ว');
  end if;
  n."Holder" := pc_txt(p->>'holder', 'ผู้ถือเงิน', 100);
  n."Note" := pc_txt(p->>'note', 'หมายเหตุ', 500);
  update pc_holds set "Purpose" = n."Purpose", "PayTo" = n."PayTo", "Source" = n."Source", "SourceDetail" = n."SourceDetail",
    "Amount" = n."Amount", "ReceivedDate" = n."ReceivedDate", "Holder" = n."Holder", "Note" = n."Note"
  where "HoldId" = h."HoldId" returning * into n;
  perform pc_audit(usr, 'แก้ไขเงินรอจ่าย', 'Hold', h."HoldId", jsonb_build_object('before', to_jsonb(h), 'after', to_jsonb(n)));
  perform pc_hold_sync(h."HoldId");
  select * into n from pc_holds where "HoldId" = h."HoldId";
  return to_jsonb(n);
end $$;

-- ยกเลิกทั้งรายการ (บันทึกซ้ำ/ผิด) ได้เมื่อยังไม่มีการจ่าย
create or replace function pc_hold_cancel(p jsonb, usr text) returns jsonb language plpgsql as $$
declare h pc_holds; reason text;
begin
  h := pc_hold_get(p->>'holdId');
  reason := pc_req(p->>'reason', 'เหตุผล', 500);
  if char_length(reason) < 3 then perform pc_err('กรุณาระบุเหตุผลให้ชัดเจน'); end if;
  if exists(select 1 from pc_hold_pays where "HoldId" = h."HoldId") then
    perform pc_err('รายการนี้มีการจ่ายแล้ว — ถ้าบันทึกผิด ให้ลบรายการจ่ายก่อน แล้วค่อยยกเลิก');
  end if;
  update pc_holds set "Status" = 'ยกเลิก', "CancelReason" = reason where "HoldId" = h."HoldId";
  perform pc_audit(usr, 'ยกเลิกเงินรอจ่าย', 'Hold', h."HoldId", jsonb_build_object('reason', reason, 'before', to_jsonb(h)));
  return jsonb_build_object('holdId', h."HoldId");
end $$;

-- จุดเรียกเดียวจากหน้าเว็บ
create or replace function pc_api(action text, payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare usr text; p jsonb := coalesce(payload, '{}'); res jsonb;
begin
  usr := pc_user();
  perform pg_advisory_xact_lock(7311001);   -- ทำทีละรายการ กันตัวเลขชนกัน
  perform pc_dup(p->>'clientRequestId');
  res := case action
    when 'createTransaction' then pc_create_txn(p, usr)
    when 'payTransaction' then pc_pay_txn(p, usr)
    when 'recordBill' then pc_record_bill(p, usr)
    when 'closeTransaction' then pc_close_txn(p, usr)
    when 'cancelTransaction' then pc_cancel_txn(p, usr)
    when 'updateTransaction' then pc_update_txn(p, usr)
    when 'openRound' then pc_open_round_act(p, usr)
    when 'addTopup' then pc_add_topup(p, usr)
    when 'addCashCount' then pc_add_count(p, usr)
    when 'closeRound' then pc_close_round_act(p, usr)
    when 'createReport' then pc_create_report(p, usr)
    when 'saveSettings' then pc_save_settings(p, usr)
    when 'addCategory' then pc_add_category(p, usr)
    when 'deleteRecord' then pc_delete(p, usr)
    when 'saveLine' then pc_staff_act(action, p, usr)
    when 'addStaff' then pc_staff_act(action, p, usr)
    when 'unbindStaff' then pc_staff_act(action, p, usr)
    when 'setStaffActive' then pc_staff_act(action, p, usr)
    when 'holdAdd' then pc_hold_add(p, usr)
    when 'holdPay' then pc_hold_pay(p, usr)
    when 'holdFund' then pc_hold_fund(p, usr)
    when 'holdPayEdit' then pc_hold_pay_edit(p, usr)
    when 'holdPayDelete' then pc_hold_pay_del(p, usr)
    when 'holdCancel' then pc_hold_cancel(p, usr)
    when 'holdEdit' then pc_hold_edit(p, usr)
    else null end;
  if res is null then perform pc_err('ไม่รู้จักคำสั่ง ' || coalesce(action, '')); end if;
  if action = 'deleteRecord' and coalesce(p->>'kind', '') = 'topup' then perform pc_hold_unlink_topup(btrim(coalesce(p->>'id', ''))); end if;
  if action = 'payTransaction' then perform pc_notify_paid(p->>'txnId'); end if;
  perform pc_check_low();
  return res;
end $$;

-- ฟังก์ชันย่อยเรียกตรงไม่ได้
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.proname like 'pc\_hold%' loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;
grant execute on function pc_api(text, jsonb) to authenticated;


-- ===== บิลรอจ่ายจากเงินสดย่อย (เหมือน update-pc-bills.sql) =====
-- =====================================================================
-- อัปเดต: บิลรอจ่ายจากเงินสดย่อย (ค่าโทรศัพท์ ค่าอินเทอร์เน็ต ฯลฯ ที่เอาเงินกองกลางไปจ่าย)
-- นำเข้าจาก PLAYLST2.CSV (ใบรับวางบิลเล่ม 2) หรือเพิ่มเอง → ขึ้นเตือนที่หน้าแรกจนกว่าจะกด "จ่ายแล้ว"
-- กดจ่ายแล้ว = ระบบสร้างรายการเบิกเงินสดย่อย (PE...) ให้ พร้อมเลขที่ใบเสร็จ
-- + เก็บการตั้งค่าพิมพ์ใบสำคัญจ่ายไว้ในฐานข้อมูล (ทุกเครื่องใช้ค่าเดียวกัน)
-- รันใน Supabase → SQL Editor (รันซ้ำได้ ไม่เสียข้อมูล)
-- =====================================================================

create table if not exists pc_bills (
  "BillId" text primary key,                 -- B-0001
  "Ref" text not null default '',             -- เลขที่ใบรับวางบิล เช่น PL02/69120001
  "Vendor" text not null default '',
  "VendorCode" text not null default '',
  "DocDate" date,                             -- วันที่รับวางบิล
  "DueDate" date,                             -- วันนัดจ่าย
  "Amount" numeric(14,2) not null default 0,
  "Detail" text not null default '',          -- บิลย่อย (BV / เลขที่บิล)
  "Note" text not null default '',
  "Status" text not null default 'รอจ่าย',    -- รอจ่าย / จ่ายแล้ว / ยกเลิก
  "TxnId" text not null default '',           -- รายการเงินสดย่อยที่จ่าย (PE...)
  "PaidDate" date,
  "ReceiptNo" text not null default '',
  "CancelReason" text not null default '',
  "Source" text not null default 'เพิ่มเอง',
  "CreatedAt" text not null default '',
  "CreatedBy" text not null default ''
);
alter table pc_bills enable row level security;
revoke all on pc_bills from anon, authenticated;
grant select on pc_bills to authenticated;
drop policy if exists pc_read on pc_bills;
create policy pc_read on pc_bills for select to authenticated using (true);

alter table pc_bills add column if not exists "Wht" numeric(14,2) not null default 0;
alter table pc_bills add column if not exists "Net" numeric(14,2) not null default 0;
alter table pc_bills add column if not exists "CertNo" text not null default '';

-- ภาษีของรายการเงินสดย่อย (ใช้กับการจ่ายบิล: ยอดก่อน VAT / VAT / หัก ณ ที่จ่ายหลายอัตรา) — ใบสำคัญจ่ายพิมพ์ Dr ค่าใช้จ่าย + ภาษีซื้อ, Cr หัก ณ ที่จ่าย + เงินสด
create table if not exists pc_txn_tax (
  "TxnId" text primary key,
  "Gross" numeric(14,2) not null default 0,     -- ยอดตามใบเสร็จ (รวม VAT)
  "VatBase" numeric(14,2) not null default 0,   -- ยอดก่อน VAT
  "Vat" numeric(14,2) not null default 0,       -- ภาษีซื้อ
  "Wht" numeric(14,2) not null default 0,       -- หัก ณ ที่จ่ายรวม
  "WhtLines" jsonb not null default '[]',       -- [{label, base, rate, amount}]
  "CertNo" text not null default '',            -- เลขที่หนังสือรับรอง 50 ทวิ
  "CreatedAt" text not null default ''
);
alter table pc_txn_tax enable row level security;
revoke all on pc_txn_tax from anon, authenticated;
grant select on pc_txn_tax to authenticated;
drop policy if exists pc_read on pc_txn_tax;
create policy pc_read on pc_txn_tax for select to authenticated using (true);

create or replace function pc_bill_insert(it jsonb, src text, usr text) returns text language plpgsql as $$
declare id text; amt numeric; ref text := pc_txt(it->>'ref', 'เลขที่ใบวางบิล', 60);
begin
  amt := pc_money(it->>'amount', 'ยอดเงิน');
  if amt <= 0 then perform pc_err('ยอดเงินต้องมากกว่า 0'); end if;
  if ref <> '' and exists(select 1 from pc_bills where "Ref" = ref and "Amount" = amt and "Status" <> 'ยกเลิก') then return null; end if;   -- ซ้ำ ข้าม
  id := pc_next_id('B', 4, 'pc_bills', 'BillId');
  insert into pc_bills("BillId", "Ref", "Vendor", "VendorCode", "DocDate", "DueDate", "Amount", "Detail", "Note", "Source", "CreatedAt", "CreatedBy")
  values (id, ref, pc_req(it->>'vendor', 'ชื่อผู้รับเงิน / ผู้จำหน่าย', 200), pc_txt(it->>'vendorCode', 'รหัสผู้จำหน่าย', 60),
          nullif(btrim(coalesce(it->>'docDate', '')), '')::date, pc_date(it->>'dueDate', 'วันนัดจ่าย'), amt,
          pc_txt(it->>'detail', 'รายละเอียดบิล', 1000), pc_txt(it->>'note', 'หมายเหตุ', 500), src, pc_now(), usr);
  return id;
end $$;

-- เพิ่มบิลเอง 1 ใบ
create or replace function pc_bill_add(p jsonb, usr text) returns jsonb language plpgsql as $$
declare id text;
begin
  id := pc_bill_insert(p, 'เพิ่มเอง', usr);
  if id is null then perform pc_err('มีใบวางบิลเลขที่นี้ ยอดนี้ อยู่แล้ว'); end if;
  perform pc_audit(usr, 'เพิ่มบิลรอจ่าย', 'Bill', id, p);
  return jsonb_build_object('billId', id);
end $$;

-- นำเข้าจาก PLAYLST2 (หลายใบ) · ซ้ำ (เลขที่ + ยอด) ข้ามให้
create or replace function pc_bill_import(p jsonb, usr text) returns jsonb language plpgsql as $$
declare it jsonb; id text; added int := 0; skipped int := 0;
begin
  if jsonb_typeof(p->'items') <> 'array' then perform pc_err('ไม่มีรายการให้นำเข้า'); end if;
  for it in select * from jsonb_array_elements(p->'items') loop
    id := pc_bill_insert(it, 'นำเข้า PLAYLST2', usr);
    if id is null then skipped := skipped + 1; else added := added + 1; end if;
  end loop;
  perform pc_audit(usr, 'นำเข้าบิลรอจ่าย', 'Bill', '', jsonb_build_object('added', added, 'skipped', skipped));
  return jsonb_build_object('added', added, 'skipped', skipped);
end $$;

-- คำนวณ VAT / หัก ณ ที่จ่าย (สูงสุด 3 อัตรา) จากยอดรวมตามบิล
create or replace function pc_tax_calc(gross numeric, p jsonb) returns jsonb language plpgsql as $$
declare vat numeric; base numeric; wl jsonb := '[]'; w jsonb; wb numeric; wr numeric; wa numeric; wht numeric := 0; net numeric;
begin
  vat := coalesce(nullif(btrim(coalesce(p->>'vat', '')), '')::numeric, 0);
  if vat < 0 then perform pc_err('ภาษีซื้อต้องไม่ติดลบ'); end if;
  base := round(gross - vat, 2);
  if base <= 0 then perform pc_err('ยอดก่อน VAT ไม่ถูกต้อง'); end if;
  if jsonb_typeof(p->'wht') = 'array' then
    if jsonb_array_length(p->'wht') > 3 then perform pc_err('หัก ณ ที่จ่ายใส่ได้ไม่เกิน 3 อัตรา'); end if;
    for w in select * from jsonb_array_elements(p->'wht') loop
      wb := coalesce(nullif(btrim(coalesce(w->>'base', '')), '')::numeric, 0);
      wr := coalesce(nullif(btrim(coalesce(w->>'rate', '')), '')::numeric, 0);
      if wb = 0 and wr = 0 then continue; end if;
      if wb <= 0 or wr <= 0 or wr > 15 then perform pc_err('หัก ณ ที่จ่าย: ยอดเงินและอัตรา % ต้องถูกต้อง'); end if;
      wa := round(wb * wr / 100, 2); wht := wht + wa;
      wl := wl || jsonb_build_array(jsonb_build_object('label', left(coalesce(nullif(btrim(w->>'label'), ''), 'ค่าบริการ'), 60), 'base', wb, 'rate', wr, 'amount', wa));
    end loop;
  end if;
  net := round(gross - wht, 2);
  if net <= 0 then perform pc_err('ยอดจ่ายจริงต้องมากกว่า 0'); end if;
  return jsonb_build_object('base', base, 'vat', vat, 'wht', wht, 'lines', wl, 'net', net);
end $$;

-- มีคนจ่ายเงินตัวเองไปก่อน + มี VAT / หัก ณ ที่จ่าย: ยอดเบิกคืน = ยอดบิล − หัก ณ ที่จ่าย
create or replace function pc_create_txn_tax(p jsonb, usr text) returns jsonb language plpgsql as $$
declare gross numeric; tc jsonb; res jsonb;
begin
  gross := pc_money(p->>'gross', 'ยอดรวมตามบิล');
  tc := pc_tax_calc(gross, p);
  res := pc_create_txn(p || jsonb_build_object('requestedAmount', (tc->>'net'),
           'note', trim(both ' ·' from coalesce(p->>'note', '') || case when (tc->>'wht')::numeric > 0 then ' · ยอดบิล ' || to_char(gross, 'FM999,999,990.00') || ' หัก ณ ที่จ่าย ' || to_char((tc->>'wht')::numeric, 'FM999,999,990.00') else '' end)), usr);
  insert into pc_txn_tax("TxnId", "Gross", "VatBase", "Vat", "Wht", "WhtLines", "CertNo", "CreatedAt")
  values (res->>'txnId', gross, (tc->>'base')::numeric, (tc->>'vat')::numeric, (tc->>'wht')::numeric, tc->'lines', pc_txt(p->>'certNo', 'เลขที่หนังสือรับรอง', 60), pc_now());
  return res || jsonb_build_object('net', (tc->>'net')::numeric, 'wht', (tc->>'wht')::numeric);
end $$;

-- จ่ายแล้ว: สร้างรายการเงินสดย่อย (จ่ายจากกองกลาง ปิดรายการทันที) แล้วผูกกับบิล
-- มี VAT / หัก ณ ที่จ่าย: เงินกองกลางออกเท่ายอดจ่ายจริง (ยอดบิล − หัก ณ ที่จ่าย)
create or replace function pc_bill_pay(p jsonb, usr text) returns jsonb language plpgsql as $$
declare b pc_bills; d date; rc text; res jsonb; tid text; who text; base numeric; vat numeric; wl jsonb := '[]'; w jsonb;
        wb numeric; wr numeric; wa numeric; wht numeric := 0; net numeric; lbl text;
begin
  select * into b from pc_bills where "BillId" = btrim(coalesce(p->>'billId', '')) for update;
  if not found then perform pc_err('ไม่พบบิลนี้ — รีเฟรชแล้วลองใหม่'); end if;
  if b."Status" <> 'รอจ่าย' then perform pc_err(case when b."Status" = 'จ่ายแล้ว' then 'บิลนี้จ่ายไปแล้ว' else 'บิลนี้ถูกยกเลิกแล้ว' end); end if;
  d := pc_date(p->>'paidDate', 'วันที่จ่าย');
  rc := pc_req(p->>'receiptNo', 'เลขที่ใบเสร็จ', 60);
  who := coalesce(nullif(btrim(p->>'requester'), ''), nullif(pc_setting('custodianName'), ''), usr);
  -- VAT
  vat := coalesce(nullif(btrim(coalesce(p->>'vat', '')), '')::numeric, 0);
  if vat < 0 then perform pc_err('ภาษีซื้อต้องไม่ติดลบ'); end if;
  base := round(b."Amount" - vat, 2);
  if base <= 0 then perform pc_err('ยอดก่อน VAT ไม่ถูกต้อง'); end if;
  -- หัก ณ ที่จ่าย (สูงสุด 3 อัตรา)
  if jsonb_typeof(p->'wht') = 'array' then
    if jsonb_array_length(p->'wht') > 3 then perform pc_err('หัก ณ ที่จ่ายใส่ได้ไม่เกิน 3 อัตรา'); end if;
    for w in select * from jsonb_array_elements(p->'wht') loop
      wb := coalesce(nullif(btrim(coalesce(w->>'base', '')), '')::numeric, 0);
      wr := coalesce(nullif(btrim(coalesce(w->>'rate', '')), '')::numeric, 0);
      if wb = 0 and wr = 0 then continue; end if;
      if wb <= 0 or wr <= 0 or wr > 15 then perform pc_err('หัก ณ ที่จ่าย: ยอดเงินและอัตรา % ต้องถูกต้อง'); end if;
      lbl := coalesce(nullif(btrim(w->>'label'), ''), 'ค่าบริการ');
      wa := round(wb * wr / 100, 2);
      wht := wht + wa;
      wl := wl || jsonb_build_array(jsonb_build_object('label', left(lbl, 60), 'base', wb, 'rate', wr, 'amount', wa));
    end loop;
  end if;
  net := round(b."Amount" - wht, 2);
  if net <= 0 then perform pc_err('ยอดจ่ายจริงต้องมากกว่า 0'); end if;
  res := pc_create_txn(jsonb_build_object(
    'txnType', 'reimburse', 'requestDate', d::text, 'requester', who,
    'description', coalesce(nullif(btrim(p->>'description'), ''), b."Vendor") || case when b."Ref" <> '' then ' (ใบวางบิล ' || b."Ref" || ')' else '' end,
    'category', p->>'category', 'requestedAmount', net::text,
    'docStatus', 'ครบแล้ว', 'voucherNo', rc, 'payee', b."Vendor", 'docLocation', '',
    'note', 'จ่ายบิลรอจ่าย ' || b."BillId" || case when wht > 0 then ' · ยอดบิล ' || to_char(b."Amount", 'FM999,999,990.00') || ' หัก ณ ที่จ่าย ' || to_char(wht, 'FM999,999,990.00') else '' end,
    'payNow', true, 'paidDate', d::text, 'payChannel', coalesce(nullif(p->>'payChannel', ''), 'เงินสด')), usr);
  tid := res->>'txnId';
  insert into pc_txn_tax("TxnId", "Gross", "VatBase", "Vat", "Wht", "WhtLines", "CertNo", "CreatedAt")
  values (tid, b."Amount", base, vat, wht, wl, pc_txt(p->>'certNo', 'เลขที่หนังสือรับรอง', 60), pc_now())
  on conflict ("TxnId") do update set "Gross" = excluded."Gross", "VatBase" = excluded."VatBase", "Vat" = excluded."Vat", "Wht" = excluded."Wht", "WhtLines" = excluded."WhtLines", "CertNo" = excluded."CertNo";
  update pc_bills set "Status" = 'จ่ายแล้ว', "TxnId" = tid, "PaidDate" = d, "ReceiptNo" = rc, "Wht" = wht, "Net" = net, "CertNo" = pc_txt(p->>'certNo', 'เลขที่หนังสือรับรอง', 60) where "BillId" = b."BillId";
  perform pc_audit(usr, 'จ่ายบิลรอจ่าย', 'Bill', b."BillId", jsonb_build_object('TxnId', tid, 'ReceiptNo', rc, 'Vat', vat, 'Wht', wht, 'Net', net));
  return jsonb_build_object('billId', b."BillId", 'txnId', tid, 'net', net, 'wht', wht);
end $$;

-- แก้ไขบิลที่ยังรอจ่าย
create or replace function pc_bill_edit(p jsonb, usr text) returns jsonb language plpgsql as $$
declare b pc_bills; n pc_bills; amt numeric;
begin
  select * into b from pc_bills where "BillId" = btrim(coalesce(p->>'billId', '')) for update;
  if not found then perform pc_err('ไม่พบบิลนี้ — รีเฟรชแล้วลองใหม่'); end if;
  if b."Status" <> 'รอจ่าย' then perform pc_err(case when b."Status" = 'จ่ายแล้ว' then 'บิลนี้จ่ายไปแล้ว แก้ไม่ได้' else 'บิลนี้ถูกยกเลิกแล้ว' end); end if;
  amt := pc_money(p->>'amount', 'ยอดเงิน');
  if amt <= 0 then perform pc_err('ยอดเงินต้องมากกว่า 0'); end if;
  update pc_bills set "Vendor" = pc_req(p->>'vendor', 'ชื่อผู้รับเงิน / ผู้จำหน่าย', 200), "Ref" = pc_txt(p->>'ref', 'เลขที่ใบวางบิล', 60),
    "DueDate" = pc_date(p->>'dueDate', 'วันนัดจ่าย'), "Amount" = amt, "Note" = pc_txt(p->>'note', 'หมายเหตุ', 500)
  where "BillId" = b."BillId" returning * into n;
  perform pc_audit(usr, 'แก้ไขบิลรอจ่าย', 'Bill', b."BillId", jsonb_build_object('before', to_jsonb(b), 'after', to_jsonb(n)));
  return to_jsonb(n);
end $$;

-- ยกเลิกบิล (บันทึกผิด / ไม่ได้จ่ายจากเงินสดย่อย)
create or replace function pc_bill_cancel(p jsonb, usr text) returns jsonb language plpgsql as $$
declare b pc_bills; reason text;
begin
  select * into b from pc_bills where "BillId" = btrim(coalesce(p->>'billId', '')) for update;
  if not found then perform pc_err('ไม่พบบิลนี้ — รีเฟรชแล้วลองใหม่'); end if;
  if b."Status" <> 'รอจ่าย' then perform pc_err(case when b."Status" = 'จ่ายแล้ว' then 'บิลนี้จ่ายไปแล้ว' else 'บิลนี้ถูกยกเลิกแล้ว' end); end if;
  reason := pc_req(p->>'reason', 'เหตุผล', 500);
  if char_length(reason) < 3 then perform pc_err('กรุณาระบุเหตุผลให้ชัดเจน'); end if;
  update pc_bills set "Status" = 'ยกเลิก', "CancelReason" = reason where "BillId" = b."BillId";
  perform pc_audit(usr, 'ยกเลิกบิลรอจ่าย', 'Bill', b."BillId", jsonb_build_object('reason', reason));
  return jsonb_build_object('billId', b."BillId");
end $$;

-- ถ้ารายการเงินสดย่อยที่จ่ายบิลถูกลบ/ยกเลิก → บิลกลับเป็น "รอจ่าย"
create or replace function pc_bill_unlink_txn(tid text) returns void language plpgsql as $$
begin
  if exists(select 1 from pc_txns t where t."TxnId" = tid and t."Status" <> 'ยกเลิก') then return; end if;
  update pc_bills b set "Status" = 'รอจ่าย', "TxnId" = '', "PaidDate" = null, "ReceiptNo" = '', "Wht" = 0, "Net" = 0, "CertNo" = ''
  where b."TxnId" = tid and b."TxnId" <> '';
  delete from pc_txn_tax where "TxnId" = tid;
end $$;

-- ===== การตั้งค่าพิมพ์ใบสำคัญจ่าย เก็บในฐานข้อมูล (ค่ากลาง ทุกเครื่อง) =====
create or replace function pc_vp_num(x text, lo numeric, hi numeric, dflt numeric, label text) returns numeric language plpgsql immutable as $$
declare n numeric;
begin
  if coalesce(btrim(x), '') = '' then return dflt; end if;
  begin n := btrim(x)::numeric; exception when others then perform pc_err(label || ' ต้องเป็นตัวเลข'); end;
  if n < lo or n > hi then perform pc_err(label || ' ต้องอยู่ระหว่าง ' || lo || ' ถึง ' || hi); end if;
  return n;
end $$;

create or replace function pc_save_voucher_print(p jsonb, usr text) returns jsonb language plpgsql as $$
declare m text; v jsonb; old text;
begin
  m := coalesce(nullif(btrim(p->>'mode'), ''), 'full');
  if m not in ('new', 'full', 'items') then perform pc_err('รูปแบบใบสำคัญจ่ายไม่ถูกต้อง'); end if;
  v := jsonb_build_object('mode', m,
    'x', pc_vp_num(p->>'x', -30, 30, 0, 'เลื่อนขวา'), 'y', pc_vp_num(p->>'y', -30, 30, 0, 'เลื่อนลง'),
    'scale', pc_vp_num(p->>'scale', 50, 150, 100, 'ขนาด'), 'font', pc_vp_num(p->>'font', 50, 150, 100, 'ตัวอักษร'),
    'preparer', pc_txt(p->>'preparer', 'ชื่อผู้ลงบัญชี', 50),
    'sx', pc_vp_num(p->>'sx', 50, 200, 100, 'ยืดแนวนอน'), 'sy', pc_vp_num(p->>'sy', 50, 200, 100, 'ยืดแนวตั้ง'),
    'pw', pc_vp_num(p->>'pw', 100, 400, 210, 'กว้างกระดาษ'), 'ph', pc_vp_num(p->>'ph', 100, 400, 148, 'สูงกระดาษ'));
  old := pc_setting('voucherPrint');
  perform pc_set_setting('voucherPrint', v::text);
  perform pc_audit(usr, 'ตั้งค่าพิมพ์ใบสำคัญจ่าย', 'Settings', 'voucherPrint', jsonb_build_object('from', old, 'to', v));
  return v;
end $$;

create or replace function pc_public_settings() returns jsonb language sql stable as $$
  select jsonb_build_object(
    'companyName', pc_setting('companyName'), 'custodianName', pc_setting('custodianName'),
    'custodianEmail', pc_setting('custodianEmail'), 'targetFloat', pc_setting('targetFloat'),
    'categories', to_jsonb(pc_categories()), 'maxPerTxn', pc_setting('maxPerTxn'), 'lowAlert', pc_setting('lowAlert'), 'liffId', pc_setting('liffId'), 'notifyStaff', pc_setting('notifyStaff'),
    'pettyPolicy', pc_setting('pettyPolicy'), 'voucherPrint', pc_setting('voucherPrint')) $$;

-- แก้ "จ่ายให้" (ชื่อตามบิล ที่พิมพ์ในใบสำคัญจ่าย) อย่างเดียว — ผู้ขอเบิกยังเป็นชื่อพนักงานเหมือนเดิม
create or replace function pc_set_payee(p jsonb, usr text) returns jsonb language plpgsql as $$
declare t pc_txns; v text;
begin
  t := pc_get_txn(p->>'txnId');
  if t."Status" = 'ยกเลิก' then perform pc_err('รายการที่ยกเลิกแล้วแก้ไม่ได้'); end if;
  v := pc_txt(p->>'payee', 'จ่ายให้ (ชื่อตามบิล)', 200);
  if v = btrim(t."Requester") then v := ''; end if;     -- ชื่อเดียวกับผู้ขอเบิก ไม่ต้องเก็บซ้ำ
  if v is not distinct from t."Payee" then return jsonb_build_object('txnId', t."TxnId", 'payee', v); end if;
  update pc_txns set "Payee" = v, "UpdatedAt" = pc_now(), "UpdatedBy" = usr where "TxnId" = t."TxnId";
  perform pc_audit(usr, 'แก้ชื่อจ่ายให้ (ใบสำคัญจ่าย)', 'Transaction', t."TxnId", jsonb_build_object('from', t."Payee", 'to', v));
  return jsonb_build_object('txnId', t."TxnId", 'payee', v);
end $$;

create or replace function pc_api(action text, payload jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare usr text; p jsonb := coalesce(payload, '{}'); res jsonb;
begin
  usr := pc_user();
  perform pg_advisory_xact_lock(7311001);   -- ทำทีละรายการ กันตัวเลขชนกัน
  perform pc_dup(p->>'clientRequestId');
  res := case action
    when 'createTransaction' then pc_create_txn(p, usr)
    when 'payTransaction' then pc_pay_txn(p, usr)
    when 'recordBill' then pc_record_bill(p, usr)
    when 'closeTransaction' then pc_close_txn(p, usr)
    when 'cancelTransaction' then pc_cancel_txn(p, usr)
    when 'updateTransaction' then pc_update_txn(p, usr)
    when 'openRound' then pc_open_round_act(p, usr)
    when 'addTopup' then pc_add_topup(p, usr)
    when 'addCashCount' then pc_add_count(p, usr)
    when 'closeRound' then pc_close_round_act(p, usr)
    when 'createReport' then pc_create_report(p, usr)
    when 'saveSettings' then pc_save_settings(p, usr)
    when 'addCategory' then pc_add_category(p, usr)
    when 'deleteRecord' then pc_delete(p, usr)
    when 'saveLine' then pc_staff_act(action, p, usr)
    when 'addStaff' then pc_staff_act(action, p, usr)
    when 'unbindStaff' then pc_staff_act(action, p, usr)
    when 'setStaffActive' then pc_staff_act(action, p, usr)
    when 'holdAdd' then pc_hold_add(p, usr)
    when 'holdPay' then pc_hold_pay(p, usr)
    when 'holdFund' then pc_hold_fund(p, usr)
    when 'holdPayEdit' then pc_hold_pay_edit(p, usr)
    when 'holdPayDelete' then pc_hold_pay_del(p, usr)
    when 'holdCancel' then pc_hold_cancel(p, usr)
    when 'holdEdit' then pc_hold_edit(p, usr)
    when 'billAdd' then pc_bill_add(p, usr)
    when 'billImport' then pc_bill_import(p, usr)
    when 'billPay' then pc_bill_pay(p, usr)
    when 'billEdit' then pc_bill_edit(p, usr)
    when 'billCancel' then pc_bill_cancel(p, usr)
    when 'createTxnTax' then pc_create_txn_tax(p, usr)
    when 'saveVoucherPrint' then pc_save_voucher_print(p, usr)
    when 'setPayee' then pc_set_payee(p, usr)
    else null end;
  if res is null then perform pc_err('ไม่รู้จักคำสั่ง ' || coalesce(action, '')); end if;
  if action = 'deleteRecord' and coalesce(p->>'kind', '') = 'topup' then perform pc_hold_unlink_topup(btrim(coalesce(p->>'id', ''))); end if;
  if action = 'deleteRecord' and coalesce(p->>'kind', '') in ('txn', 'transaction') then perform pc_bill_unlink_txn(btrim(coalesce(p->>'id', ''))); end if;
  if action = 'cancelTransaction' then perform pc_bill_unlink_txn(btrim(coalesce(p->>'txnId', ''))); end if;
  if action = 'payTransaction' then perform pc_notify_paid(p->>'txnId'); end if;
  perform pc_check_low();
  return res;
end $$;

do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and (p.proname like 'pc\_bill%' or p.proname like 'pc\_hold%' or p.proname in ('pc_tax_calc', 'pc_create_txn_tax', 'pc_save_voucher_print', 'pc_vp_num', 'pc_set_payee')) loop
    execute format('revoke all on function %s from public, anon, authenticated', f.sig);
  end loop;
end $$;
grant execute on function pc_api(text, jsonb) to authenticated;


-- เสร็จ
select 'ติดตั้งระบบเงินสดย่อยเรียบร้อย ✓' as result;
