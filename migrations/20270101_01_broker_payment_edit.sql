-- Direct broker edits: preserve document and journal identity; audit old/new lines.
-- Run as the migration owner. No historical financial backfill is performed.
ALTER TABLE public.broker_collections
  ADD COLUMN edit_version integer NOT NULL DEFAULT 1,
  ADD COLUMN edit_reason text NOT NULL DEFAULT '',
  ADD COLUMN ref text NOT NULL DEFAULT '';
ALTER TABLE public.broker_payments
  ADD COLUMN edit_version integer NOT NULL DEFAULT 1,
  ADD COLUMN edit_reason text NOT NULL DEFAULT '',
  ADD COLUMN ref text NOT NULL DEFAULT '';

CREATE FUNCTION private.broker_increment_edit_version()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
BEGIN
  -- Ignore any supplied version, including direct owner UPDATEs.
  NEW.edit_version := OLD.edit_version + 1;
  RETURN NEW;
END;
$function$;
CREATE TRIGGER a05_broker_edit_version BEFORE UPDATE ON public.broker_collections
FOR EACH ROW EXECUTE FUNCTION private.broker_increment_edit_version();
CREATE TRIGGER a05_broker_edit_version BEFORE UPDATE ON public.broker_payments
FOR EACH ROW EXECUTE FUNCTION private.broker_increment_edit_version();

-- GUC is only an identifier: independently validate authorization and source ownership.
-- Migration02 consumes this private helper for line deletion and first-insert header refresh.
CREATE FUNCTION private.broker_payment_edit_context(cid uuid, eid text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $function$
  SELECT COALESCE(private.can_operate_broker(cid)
    AND EXISTS (SELECT 1 FROM public.journal_entries h
      WHERE h.company_id=cid AND h.entry=eid AND h.reverses_entry IS NULL)
    AND NOT EXISTS (SELECT 1 FROM public.journal_entries h
      WHERE h.company_id=cid AND h.reverses_entry=eid)
    AND (SELECT pg_catalog.count(*)=1 AND pg_catalog.bool_and(
        pg_catalog.current_setting('oc.broker_correction',true)=cid::text||'|'||b.tbl||'|'||b.id
        AND b.tbl IN ('broker_collections','broker_payments'))
      FROM (
        SELECT 'broker_collections' AS tbl,id::text FROM public.broker_collections WHERE company_id=cid AND journal_entry_id=eid
        UNION ALL SELECT 'broker_payments',id::text FROM public.broker_payments WHERE company_id=cid AND journal_entry_id=eid
        UNION ALL SELECT 'broker_batches',id::text FROM public.broker_batches WHERE company_id=cid AND journal_entry_id=eid
        UNION ALL SELECT 'broker_sales',id::text FROM public.broker_sales WHERE company_id=cid AND journal_entry_id=eid
      ) b),false);
$function$;

CREATE OR REPLACE FUNCTION private.guard_broker_posting()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
BEGIN
  IF TG_OP='UPDATE' AND TG_TABLE_SCHEMA='public'
     AND TG_TABLE_NAME IN ('broker_collections','broker_payments')
     AND pg_catalog.current_setting('oc.broker_correction',true)
       = OLD.company_id::text||'|'||TG_TABLE_NAME||'|'||OLD.id::text THEN
    IF NEW.company_id=OLD.company_id AND NEW.id=OLD.id AND NEW.no=OLD.no
       AND NEW.journal_entry_id=OLD.journal_entry_id
       AND pg_catalog.current_setting('oc.journal_edit',true)=OLD.company_id::text||'|'||OLD.journal_entry_id
       AND private.broker_payment_edit_context(OLD.company_id,OLD.journal_entry_id)
       AND EXISTS (SELECT 1 FROM public.journal_entries h
         WHERE h.company_id=OLD.company_id AND h.entry=OLD.journal_entry_id
           AND h.created_txid=pg_catalog.txid_current() AND h.date=NEW.date
           AND h.reverses_entry IS NULL
           AND (SELECT pg_catalog.count(*)>=2 AND pg_catalog.sum(l.debit)=NEW.amount
             AND pg_catalog.sum(l.credit)=NEW.amount
             AND pg_catalog.bool_and(private.finite_number(l.debit) AND private.finite_number(l.credit)
               AND l.debit>=0 AND l.credit>=0 AND l.debit=pg_catalog.round(l.debit,2)
               AND l.credit=pg_catalog.round(l.credit,2)
               AND ((l.debit>0 AND l.credit=0) OR (l.credit>0 AND l.debit=0))
               AND (l.no,l.date,l.project,l.kind,l.vno) IS NOT DISTINCT FROM (h.no,h.date,h.project,h.kind,h.vno))
             FROM public.journal_lines l WHERE l.company_id=h.company_id AND l.entry=h.entry))
    THEN RETURN NEW; END IF;
    RAISE EXCEPTION 'حركة الوساطة المرحّلة ثابتة؛ سياق تعديل القيد أو سطوره غير صالح';
  END IF;
  -- Original behavior for other posting paths; source-document deletion remains owner-only.
  IF TG_OP IN ('UPDATE','DELETE') AND private.is_super_admin() THEN RETURN COALESCE(NEW,OLD); END IF;
  IF TG_OP IN ('UPDATE','DELETE') AND NOT EXISTS(
    SELECT 1 FROM public.journal_entries WHERE company_id=OLD.company_id
      AND entry=OLD.journal_entry_id AND created_txid=pg_catalog.txid_current())
  THEN RAISE EXCEPTION 'حركة الوساطة المرحّلة ثابتة؛ عدّلها من نموذج المستند نفسه'; END IF;
  RETURN COALESCE(NEW,OLD);
END;
$function$;

CREATE FUNCTION private.broker_assert_balanced(p_company_id uuid, p_entry text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE h public.journal_entries%ROWTYPE; n bigint; dr numeric; cr numeric; valid boolean;
BEGIN
  SELECT * INTO h FROM public.journal_entries
    WHERE company_id=p_company_id AND entry=p_entry FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'القيد الأصلي غير موجود في هذه الشركة'; END IF;
  SELECT pg_catalog.count(*), pg_catalog.sum(l.debit), pg_catalog.sum(l.credit),
         pg_catalog.bool_and(private.finite_number(l.debit) AND private.finite_number(l.credit)
           AND l.debit>=0 AND l.credit>=0
           AND l.debit=pg_catalog.round(l.debit,2) AND l.credit=pg_catalog.round(l.credit,2)
           AND ((l.debit>0 AND l.credit=0) OR (l.credit>0 AND l.debit=0))
           AND (l.no,l.date,l.project,l.kind,l.vno) IS NOT DISTINCT FROM (h.no,h.date,h.project,h.kind,h.vno))
    INTO n,dr,cr,valid FROM public.journal_lines l
    WHERE l.company_id=p_company_id AND l.entry=p_entry;
  IF n<2 OR valid IS DISTINCT FROM true OR dr IS NULL OR dr<=0 OR dr<>cr
     OR NOT private.finite_number(dr)
     OR (h.created_txid<>pg_catalog.txid_current() AND (h.debit_total<>dr OR h.credit_total<>cr))
  THEN RAISE EXCEPTION 'القيد الأصلي غير متوازن أو لا يطابق رأس القيد'; END IF;
END;
$function$;

-- Replace active lines only. Do not delete/allocate a header or alter account balances.
-- Existing deferred oc_balanced_posting computes header totals at transaction commit.
CREATE FUNCTION private.broker_replace_post(
  p_company_id uuid, p_header public.journal_entries, p_date date, p_lines jsonb,
  p_description text, p_ref text, p_reason text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
DECLARE old_lines jsonb; new_lines jsonb; n bigint; dr numeric; cr numeric; valid boolean;
BEGIN
  IF p_header.company_id IS DISTINCT FROM p_company_id
     OR NOT private.broker_payment_edit_context(p_company_id,p_header.entry)
     OR pg_catalog.current_setting('oc.journal_edit',true) IS DISTINCT FROM p_company_id::text||'|'||p_header.entry
  THEN RAISE EXCEPTION 'سياق تعديل مستند الوساطة غير صالح'; END IF;
  SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(l) ORDER BY l.id) INTO old_lines
    FROM public.journal_lines l WHERE l.company_id=p_company_id AND l.entry=p_header.entry;
  DELETE FROM public.journal_lines WHERE company_id=p_company_id AND entry=p_header.entry;
  -- The journal guard refreshes a previously committed header on its first insert.
  -- For create/edit or repeated edits in one transaction it already has this txid;
  -- refresh only its date here. Identity, numbering and deferred totals stay untouched.
  IF p_header.created_txid=pg_catalog.txid_current() THEN
    UPDATE public.journal_entries SET date=p_date
      WHERE company_id=p_company_id AND entry=p_header.entry;
  END IF;
  INSERT INTO public.journal_lines(id,company_id,entry,no,date,project,"desc",ref,account,debit,credit,memo,kind,vno)
    SELECT p_header.entry||'-'||x.ord::text||'-e'||pg_catalog.replace(pg_catalog.gen_random_uuid()::text,'-',''),
      p_company_id,p_header.entry,p_header.no,p_date,p_header.project,p_description,p_ref,
      x.line->>'account',(x.line->>'debit')::numeric,(x.line->>'credit')::numeric,
      COALESCE(x.line->>'memo',''),p_header.kind,p_header.vno
    FROM pg_catalog.jsonb_array_elements(p_lines) WITH ORDINALITY x(line,ord);
  SELECT pg_catalog.count(*),pg_catalog.sum(l.debit),pg_catalog.sum(l.credit),
    pg_catalog.bool_and(private.finite_number(l.debit) AND private.finite_number(l.credit)
      AND l.debit>=0 AND l.credit>=0 AND l.debit=pg_catalog.round(l.debit,2) AND l.credit=pg_catalog.round(l.credit,2)
      AND ((l.debit>0 AND l.credit=0) OR (l.credit>0 AND l.debit=0))),
    pg_catalog.jsonb_agg(pg_catalog.to_jsonb(l) ORDER BY l.id)
    INTO n,dr,cr,valid,new_lines FROM public.journal_lines l
    WHERE l.company_id=p_company_id AND l.entry=p_header.entry;
  IF n<2 OR valid IS DISTINCT FROM true OR dr IS NULL OR dr<=0 OR dr<>cr OR NOT private.finite_number(dr)
  THEN RAISE EXCEPTION 'القيد المعدّل غير متوازن'; END IF;
  INSERT INTO public.audit_log(company_id,table_name,record_id,action,actor_id,actor_email,actor_name,old_data,new_data)
    VALUES(p_company_id,'journal_lines',p_header.entry,'update',auth.uid(),NULLIF(auth.jwt()->>'email',''),
      (SELECT COALESCE(raw_user_meta_data->>'full_name',email) FROM auth.users WHERE id=auth.uid() LIMIT 1),
      pg_catalog.jsonb_build_object('entry',p_header.entry,'lines',old_lines),
      pg_catalog.jsonb_build_object('entry',p_header.entry,'lines',new_lines,'reason',p_reason));
END;
$function$;

CREATE FUNCTION private.broker_edit_document(p_company_id uuid, p_record jsonb, p_payment boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $function$
#variable_conflict use_variable
DECLARE
  op text := CASE WHEN p_payment THEN 'edit_broker_payment' ELSE 'edit_broker_collection' END;
  tbl text := CASE WHEN p_payment THEN 'broker_payments' ELSE 'broker_collections' END;
  k text; reason text; expected integer; rid uuid; d date; amount numeric;
  old_row jsonb; new_row jsonb; r jsonb; h public.journal_entries%ROWTYPE;
  party text; channel text; src text; dst text; advacct text; notes text; reference text;
  outstanding numeric; settled numeric; advance numeric := 0;
  lines jsonb; old_lines jsonb;
  lock_txt text; lock_date date; context_before text; journal_context_before text; linked_count bigint;
BEGIN
  IF p_company_id IS NULL OR NOT private.can_operate_broker(p_company_id)
  THEN RAISE EXCEPTION 'غير مصرح لك بالتعديل في هذه الشركة'; END IF;
  IF pg_catalog.jsonb_typeof(p_record) IS DISTINCT FROM 'object'
  THEN RAISE EXCEPTION 'بيانات التعديل مطلوبة'; END IF;
  k := p_record->>'requestKey'; reason := pg_catalog.btrim(COALESCE(p_record->>'reason',''));
  IF k IS NULL OR pg_catalog.btrim(k)='' OR pg_catalog.length(k)>128
  THEN RAISE EXCEPTION 'مفتاح طلب التعديل مطلوب وصالح لكل طلب'; END IF;
  IF pg_catalog.length(reason)<3 THEN RAISE EXCEPTION 'سبب التعديل مطلوب: اكتب سببًا واضحًا للتعديل'; END IF;
  IF COALESCE(p_record->>'expectedVersion','') !~ '^[1-9][0-9]*$'
  THEN RAISE EXCEPTION 'نسخة المستند المتوقعة مطلوبة وصالحة'; END IF;
  expected := (p_record->>'expectedVersion')::integer;
  rid := NULLIF(p_record->>'id','')::uuid;
  IF rid IS NULL THEN RAISE EXCEPTION 'معرف المستند مطلوب'; END IF;
  PERFORM private.lock_company(p_company_id);
  -- Retry precedes the version check: the original successful payload is replayed.
  r := private.request_result(p_company_id,op,k,p_record);
  IF r IS NOT NULL THEN RETURN r; END IF;
  IF p_payment THEN
    SELECT pg_catalog.to_jsonb(b) INTO old_row FROM public.broker_payments b
      WHERE b.company_id=p_company_id AND b.id=rid FOR UPDATE;
  ELSE
    SELECT pg_catalog.to_jsonb(b) INTO old_row FROM public.broker_collections b
      WHERE b.company_id=p_company_id AND b.id=rid FOR UPDATE;
  END IF;
  IF old_row IS NULL THEN RAISE EXCEPTION 'المستند غير موجود في هذه الشركة'; END IF;
  IF (old_row->>'edit_version')::integer<>expected
  THEN RAISE EXCEPTION 'نسخة المستند تغيرت؛ حدّث البيانات وأعد المحاولة'; END IF;
  d := NULLIF(pg_catalog.btrim(p_record->>'date'),'')::date;
  amount := (p_record->>'amount')::numeric;
  IF d IS NULL THEN RAISE EXCEPTION 'تاريخ الحركة مطلوب'; END IF;
  IF amount IS NULL OR NOT private.finite_number(amount) OR amount<=0 OR amount<>pg_catalog.round(amount,2)
  THEN RAISE EXCEPTION 'مبلغ التعديل يجب أن يكون رقمًا محدودًا موجبًا بدقة منزلتين'; END IF;
  notes := pg_catalog.btrim(COALESCE(p_record->>'notes',''));
  party := pg_catalog.btrim(COALESCE(p_record->>CASE WHEN p_payment THEN 'supplier_name' ELSE 'client_name' END,p_record->>'party',''));
  IF party='' THEN RAISE EXCEPTION 'اختر العميل أو المورد'; END IF;
  channel := COALESCE(NULLIF(pg_catalog.btrim(p_record->>CASE WHEN p_payment THEN 'source' ELSE 'destination' END),''),
                      CASE WHEN p_payment THEN 'الصندوق' ELSE 'البنك' END);
  -- Display/persist the old journal reference only when ref is omitted; no backfill.
  reference := CASE WHEN p_record ? 'ref' THEN pg_catalog.btrim(COALESCE(p_record->>'ref',''))
    ELSE COALESCE(NULLIF(old_row->>'ref',''),(SELECT l.ref FROM public.journal_lines l
      WHERE l.company_id=p_company_id AND l.entry=old_row->>'journal_entry_id' ORDER BY l.id LIMIT 1),'') END;
  IF reference='' THEN reference := CASE WHEN p_payment THEN 'PAY-' ELSE 'COL-' END || (old_row->>'no'); END IF;

  SELECT * INTO h FROM public.journal_entries
    WHERE company_id=p_company_id AND entry=old_row->>'journal_entry_id' FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'القيد الأصلي غير موجود في هذه الشركة'; END IF;
  PERFORM private.broker_assert_balanced(p_company_id,h.entry);
  IF h.date<>(old_row->>'date')::date THEN RAISE EXCEPTION 'تاريخ المستند لا يطابق القيد الأصلي'; END IF;
  IF h.reverses_entry IS NOT NULL OR EXISTS(SELECT 1 FROM public.journal_entries j
      WHERE j.company_id=p_company_id AND j.reverses_entry=h.entry)
  THEN RAISE EXCEPTION 'القيد الأصلي عكسي أو سبق عكسه'; END IF;
  SELECT pg_catalog.count(*) INTO linked_count FROM (
    SELECT 'broker_batches' AS t,b.id FROM public.broker_batches b WHERE b.company_id=p_company_id AND b.journal_entry_id=h.entry
    UNION ALL SELECT 'broker_sales',b.id FROM public.broker_sales b WHERE b.company_id=p_company_id AND b.journal_entry_id=h.entry
    UNION ALL SELECT 'broker_collections',b.id FROM public.broker_collections b WHERE b.company_id=p_company_id AND b.journal_entry_id=h.entry
    UNION ALL SELECT 'broker_payments',b.id FROM public.broker_payments b WHERE b.company_id=p_company_id AND b.journal_entry_id=h.entry
  ) linked WHERE linked.t<>tbl OR linked.id<>rid;
  IF linked_count<>0 THEN RAISE EXCEPTION 'القيد الأصلي مرتبط بمستند آخر'; END IF;
  -- Strict correction-period check: no owner/superadmin exception and no lock changes.
  SELECT NULLIF(pg_catalog.btrim(value),'') INTO lock_txt FROM public.company_info
    WHERE company_id=p_company_id AND "key"='lockDate' LIMIT 1;
  IF lock_txt IS NOT NULL THEN
    lock_date := lock_txt::date;
    IF (old_row->>'date')::date<=lock_date OR h.date<=lock_date OR d<=lock_date
    THEN RAISE EXCEPTION 'الفترة المحاسبية مقفلة حتى %؛ تاريخ الحركة القديم والجديد يجب أن يكونا بعد الإقفال',lock_date; END IF;
  END IF;

  IF p_payment THEN
    -- Preserve the current supplier lookup and source mapping exactly.
    SELECT a.code INTO dst FROM public.accounts a
      WHERE a.company_id=p_company_id AND (a.link='supplier:'||party OR a.name=party)
      ORDER BY (a.link='supplier:'||party) DESC LIMIT 1;
    dst := COALESCE(dst,'2112');
    src := CASE WHEN channel IN ('الصندوق','كاش') THEN '1111'
                WHEN channel IN ('البنك','تحويل بنكي') THEN '1112'
                WHEN channel IN ('مؤسسة صالح الحربي','شركة صالح') THEN '1134' ELSE '3211' END;
    lines := pg_catalog.jsonb_build_array(
      pg_catalog.jsonb_build_object('account',dst,'debit',amount,'credit',0,'memo','سداد للمورد '||party),
      pg_catalog.jsonb_build_object('account',src,'debit',0,'credit',amount,'memo','مصدر السداد: '||channel));
  ELSE
    dst := CASE WHEN channel IN ('الصندوق','كاش') THEN '1111'
                WHEN channel IN ('مؤسسة صالح الحربي','شركة صالح') THEN '1134' ELSE '1112' END;
    IF party IN ('مؤسسة صالح الحربي','شركة صالح') THEN src := '1134';
    ELSE src := private.ensure_broker_client_account(p_company_id,party,false); END IF;
    IF src=dst THEN RAISE EXCEPTION 'مصدر التحصيل ووجهته لا يكونان نفس الحساب'; END IF;
    -- Compute before deletion, excluding the old entry and its settlement.
    SELECT GREATEST(COALESCE(pg_catalog.sum(l.debit-l.credit),0),0) INTO outstanding
      FROM public.journal_lines l WHERE l.company_id=p_company_id AND l.account=src AND l.entry<>h.entry;
    settled := LEAST(amount,outstanding); advance := amount-settled;
    IF advance>0 THEN advacct := private.ensure_broker_client_account(p_company_id,party,true); END IF;
    lines := pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object('account',dst,'debit',amount,'credit',0,'memo','تحصيل'));
    IF settled>0 THEN lines := lines || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'account',src,'debit',0,'credit',settled,'memo','تسوية المديونية')); END IF;
    IF advance>0 THEN lines := lines || pg_catalog.jsonb_build_array(pg_catalog.jsonb_build_object(
      'account',advacct,'debit',0,'credit',advance,'memo','دفعة مقدمة من العميل')); END IF;
  END IF;

  SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(l)) INTO old_lines
    FROM public.journal_lines l WHERE l.company_id=p_company_id AND l.entry=h.entry;
  -- Exclude the old advance before replacement, including old/new parties.
  IF EXISTS (
    SELECT 1 FROM public.accounts a WHERE a.company_id=p_company_id AND a.link LIKE 'client_advance:%'
      AND (EXISTS(SELECT 1 FROM pg_catalog.jsonb_array_elements(old_lines||lines) x WHERE x->>'account'=a.code))
      AND (SELECT COALESCE(pg_catalog.sum(l.credit-l.debit),0) FROM public.journal_lines l
        WHERE l.company_id=p_company_id AND l.account=a.code AND l.entry<>h.entry)
        + (SELECT COALESCE(pg_catalog.sum((x->>'credit')::numeric-(x->>'debit')::numeric),0)
          FROM pg_catalog.jsonb_array_elements(lines) x WHERE x->>'account'=a.code)<0)
  THEN RAISE EXCEPTION 'لا يمكن إزالة دفعة مقدمة مستهلكة؛ الرصيد النهائي للعميل سيصبح سالبًا'; END IF;

  context_before := COALESCE(pg_catalog.current_setting('oc.broker_correction',true),'');
  journal_context_before := COALESCE(pg_catalog.current_setting('oc.journal_edit',true),'');
  PERFORM pg_catalog.set_config('oc.broker_correction',p_company_id::text||'|'||tbl||'|'||rid::text,true);
  PERFORM pg_catalog.set_config('oc.journal_edit',p_company_id::text||'|'||h.entry,true);
  PERFORM private.broker_replace_post(p_company_id,h,d,lines,
    CASE WHEN p_payment THEN 'سداد للمورد '||party||' من '||channel ELSE 'تحصيل من '||party||' إلى '||channel END,
    reference,reason);
  IF EXISTS (
    SELECT 1 FROM public.accounts a WHERE a.company_id=p_company_id AND a.link LIKE 'client_advance:%'
      AND EXISTS(SELECT 1 FROM pg_catalog.jsonb_array_elements(old_lines||lines) x WHERE x->>'account'=a.code)
      AND (SELECT COALESCE(pg_catalog.sum(l.credit-l.debit),0) FROM public.journal_lines l
        WHERE l.company_id=p_company_id AND l.account=a.code)<0)
  THEN RAISE EXCEPTION 'لا يمكن إزالة دفعة مقدمة مستهلكة؛ الرصيد النهائي للعميل سيصبح سالبًا'; END IF;
  IF p_payment THEN
    UPDATE public.broker_payments b SET date=d,supplier_name=party,source=channel,amount=amount,
      notes=notes,ref=reference,edit_reason=reason,journal_entry_id=h.entry
      WHERE b.company_id=p_company_id AND b.id=rid RETURNING pg_catalog.to_jsonb(b) INTO new_row;
  ELSE
    UPDATE public.broker_collections b SET date=d,client_name=party,destination=channel,amount=amount,
      advance_amount=advance,notes=notes,ref=reference,edit_reason=reason,journal_entry_id=h.entry
      WHERE b.company_id=p_company_id AND b.id=rid RETURNING pg_catalog.to_jsonb(b) INTO new_row;
  END IF;
  PERFORM pg_catalog.set_config('oc.broker_correction',context_before,true);
  PERFORM pg_catalog.set_config('oc.journal_edit',journal_context_before,true);
  -- Existing audit_row triggers record old/new data, actor, txid and edit_reason.
  r := new_row;
  PERFORM private.remember_request(p_company_id,op,k,p_record,r);
  RETURN r;
END;
$function$;

CREATE FUNCTION public.edit_broker_collection(p_company_id uuid, p_record jsonb)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $function$
  SELECT private.broker_edit_document(p_company_id,p_record,false);
$function$;
CREATE FUNCTION public.edit_broker_payment(p_company_id uuid, p_record jsonb)
RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path = '' AS $function$
  SELECT private.broker_edit_document(p_company_id,p_record,true);
$function$;

REVOKE ALL ON FUNCTION private.broker_increment_edit_version(),
  private.broker_assert_balanced(uuid,text),
  private.broker_payment_edit_context(uuid,text),
  private.broker_replace_post(uuid,public.journal_entries,date,jsonb,text,text,text),
  private.broker_edit_document(uuid,jsonb,boolean) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.edit_broker_collection(uuid,jsonb),
  public.edit_broker_payment(uuid,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.edit_broker_collection(uuid,jsonb),
  public.edit_broker_payment(uuid,jsonb) TO authenticated;

-- Apply migration01 then migration02 atomically: the latter enables validated line edits.
