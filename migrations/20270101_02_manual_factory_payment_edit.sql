-- Explicit, narrowly scoped edits. No existing financial rows are rewritten by this migration.
CREATE OR REPLACE FUNCTION private.assert_payment_edit_period(cid uuid, old_date date, new_date date)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE locked date;
BEGIN
  IF old_date IS NULL OR new_date IS NULL THEN RAISE EXCEPTION 'اكتب تاريخ الحركة'; END IF;
  SELECT NULLIF(trim(value),'')::date INTO locked FROM public.company_info WHERE company_id=cid AND "key"='lockDate' LIMIT 1;
  IF locked IS NOT NULL AND (old_date<=locked OR new_date<=locked) THEN
    RAISE EXCEPTION 'الفترة المحاسبية مقفلة حتى %؛ لا يمكن تعديل هذه الحركة', locked;
  END IF;
END $$;

CREATE OR REPLACE FUNCTION private.manual_voucher_edit_context(cid uuid, eid text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
  SELECT COALESCE(current_setting('oc.manual_voucher_edit',true),'')=cid::text||'|'||eid
    AND private.can_write_company(cid)
    AND eid ~ '^j_[0-9a-f]{8,32}$'
    AND EXISTS(SELECT 1 FROM public.journal_entries WHERE company_id=cid AND entry=eid AND kind IN ('قبض','صرف') AND reverses_entry IS NULL)
    AND NOT EXISTS(SELECT 1 FROM public.journal_entries WHERE company_id=cid AND reverses_entry=eid)
    AND NOT EXISTS(SELECT 1 FROM public.broker_collections WHERE company_id=cid AND journal_entry_id=eid)
    AND NOT EXISTS(SELECT 1 FROM public.broker_payments WHERE company_id=cid AND journal_entry_id=eid)
    AND NOT EXISTS(SELECT 1 FROM public.broker_sales WHERE company_id=cid AND journal_entry_id=eid)
    AND NOT EXISTS(SELECT 1 FROM public.broker_batches WHERE company_id=cid AND journal_entry_id=eid);
$$;

CREATE OR REPLACE FUNCTION private.journal_edit_allowed(p_company_id uuid, p_entry text)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF NOT private.is_super_admin() AND NOT private.manual_voucher_edit_context(p_company_id,p_entry) THEN
    RAISE EXCEPTION 'تعديل اليومية العامة لصاحب المنصة فقط؛ استخدم نموذج تعديل السند اليدوي';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.journal_entries WHERE company_id=p_company_id AND entry=p_entry) THEN RAISE EXCEPTION 'القيد غير موجود في هذه الشركة'; END IF;
  IF EXISTS(SELECT 1 FROM public.broker_batches WHERE company_id=p_company_id AND journal_entry_id=p_entry)
     OR EXISTS(SELECT 1 FROM public.broker_sales WHERE company_id=p_company_id AND journal_entry_id=p_entry)
     OR EXISTS(SELECT 1 FROM public.broker_payments WHERE company_id=p_company_id AND journal_entry_id=p_entry)
     OR EXISTS(SELECT 1 FROM public.broker_collections WHERE company_id=p_company_id AND journal_entry_id=p_entry) THEN
    RAISE EXCEPTION 'قيد الوساطة مرتبط بالمستند؛ عدّله من التحصيل أو السداد نفسه';
  END IF;
END $$;

CREATE OR REPLACE FUNCTION private.owner_only_delete()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  -- The exception is only deletion of lines inside the validated atomic voucher edit, not deletion of a voucher.
  IF NOT private.is_super_admin() THEN
    IF TG_TABLE_NAME='journal_lines' THEN
      IF COALESCE(current_setting('oc.journal_edit',true),'')=OLD.company_id::text||'|'||OLD.entry
         AND (private.manual_voucher_edit_context(OLD.company_id,OLD.entry) OR private.broker_payment_edit_context(OLD.company_id,OLD.entry)) THEN RETURN OLD; END IF;
    END IF;
    RAISE EXCEPTION 'الحذف لصاحب المنصة فقط';
  END IF;
  RETURN OLD;
END $$;

CREATE OR REPLACE FUNCTION private.guard_journal_line()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE h public.journal_entries%ROWTYPE; v_edit text:=COALESCE(current_setting('oc.journal_edit',true),'');
BEGIN
  IF TG_OP='UPDATE' THEN RAISE EXCEPTION 'القيد المرحّل ثابت؛ استخدم شاشة القيد أو السند المصرح بها'; END IF;
  IF TG_OP='DELETE' THEN
    IF NOT private.is_super_admin() AND NOT (v_edit=OLD.company_id::text||'|'||OLD.entry AND (private.manual_voucher_edit_context(OLD.company_id,OLD.entry) OR private.broker_payment_edit_context(OLD.company_id,OLD.entry))) THEN
      RAISE EXCEPTION 'حذف القيد المرحّل لصاحب المنصة فقط';
    END IF;
    RETURN OLD;
  END IF;
  PERFORM private.lock_company(NEW.company_id);
  INSERT INTO public.journal_entries(company_id,entry,no,date,project,kind,vno)
  VALUES(NEW.company_id,NEW.entry,NEW.no,NEW.date,NEW.project,NEW.kind,NEW.vno) ON CONFLICT(company_id,entry) DO NOTHING;
  SELECT * INTO h FROM public.journal_entries WHERE company_id=NEW.company_id AND entry=NEW.entry;
  IF h.created_txid<>txid_current() THEN
    IF v_edit=NEW.company_id::text||'|'||NEW.entry
       AND (private.is_super_admin() OR private.manual_voucher_edit_context(NEW.company_id,NEW.entry) OR private.broker_payment_edit_context(NEW.company_id,NEW.entry))
       AND NOT EXISTS(SELECT 1 FROM public.journal_lines WHERE company_id=NEW.company_id AND entry=NEW.entry) THEN
      UPDATE public.journal_entries SET no=NEW.no,date=NEW.date,project=NEW.project,kind=NEW.kind,vno=NEW.vno,created_txid=txid_current()
      WHERE company_id=NEW.company_id AND entry=NEW.entry;
      SELECT * INTO h FROM public.journal_entries WHERE company_id=NEW.company_id AND entry=NEW.entry;
    ELSE RAISE EXCEPTION 'لا يمكن إضافة سطر إلى قيد مرحّل سابق'; END IF;
  END IF;
  IF (NEW.no,NEW.date,NEW.project,NEW.kind,NEW.vno) IS DISTINCT FROM (h.no,h.date,h.project,h.kind,h.vno) THEN RAISE EXCEPTION 'سطور القيد يجب أن تحمل نفس التاريخ والرقم والمشروع ونوع السند'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.accounts WHERE company_id=NEW.company_id AND code=NEW.account AND is_active) THEN RAISE EXCEPTION 'الحساب غير موجود أو غير مفعل في هذه الشركة'; END IF;
  IF EXISTS(SELECT 1 FROM public.accounts WHERE company_id=NEW.company_id AND parent=NEW.account) THEN RAISE EXCEPTION 'الترحيل مسموح للحسابات الفرعية فقط'; END IF;
  RETURN NEW;
END $$;

CREATE OR REPLACE FUNCTION public.edit_manual_voucher(p_company_id uuid, p_entry jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE eid text:=NULLIF(trim(p_entry->>'id'),''); reason text:=trim(COALESCE(p_entry->>'reason','')); k text:=p_entry->>'requestKey';
  h public.journal_entries%ROWTYPE; ids jsonb; expected jsonb; old_rows jsonb; r jsonb; new_date date;
BEGIN
  IF p_company_id IS NULL OR NOT private.can_write_company(p_company_id) THEN RAISE EXCEPTION 'غير مصرح لك بتعديل سندات هذه الشركة'; END IF;
  PERFORM private.lock_company(p_company_id);
  IF k IS NULL OR trim(k)='' THEN RAISE EXCEPTION 'مفتاح حفظ التعديل مطلوب'; END IF;
  r:=private.request_result(p_company_id,'edit_manual_voucher',k,p_entry); IF r IS NOT NULL THEN RETURN r; END IF;
  IF eid IS NULL OR reason='' THEN RAISE EXCEPTION 'السند وسبب التعديل مطلوبان'; END IF;
  SELECT * INTO h FROM public.journal_entries WHERE company_id=p_company_id AND entry=eid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'السند غير موجود في هذه الشركة'; END IF;
  PERFORM set_config('oc.manual_voucher_edit',p_company_id::text||'|'||eid,true);
  IF NOT private.manual_voucher_edit_context(p_company_id,eid) OR h.kind IS DISTINCT FROM p_entry->>'kind' THEN
    RAISE EXCEPTION 'التعديل متاح للسند اليدوي فقط، وليس لقيد مستند آخر أو قيد معكوس';
  END IF;
  SELECT jsonb_agg(id ORDER BY id),jsonb_agg(to_jsonb(l) ORDER BY id) INTO ids,old_rows FROM public.journal_lines l WHERE company_id=p_company_id AND entry=eid;
  IF jsonb_typeof(p_entry->'expectedLineIds') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'حدّث البيانات قبل تعديل السند'; END IF;
  SELECT jsonb_agg(value ORDER BY value) INTO expected FROM jsonb_array_elements_text(p_entry->'expectedLineIds');
  IF ids IS DISTINCT FROM expected THEN RAISE EXCEPTION 'السند اتعدّل بعد فتحه؛ حدّث البيانات وأعد فتحه'; END IF;
  IF jsonb_array_length(old_rows)<>2 OR jsonb_typeof(p_entry->'lines') IS DISTINCT FROM 'array' OR jsonb_array_length(p_entry->'lines')<>2 THEN
    RAISE EXCEPTION 'السند متعدد الحسابات يحتاج مراجعة من شاشة اليومية؛ لا يمكن اختصاره في حسابين';
  END IF;
  IF (SELECT count(DISTINCT trim(value->>'account')) FROM jsonb_array_elements(p_entry->'lines'))<>2 THEN
    RAISE EXCEPTION 'السند يحتاج حسابين مختلفين';
  END IF;
  new_date:=NULLIF(p_entry->>'date','')::date;
  PERFORM private.assert_payment_edit_period(p_company_id,h.date,new_date);
  r:=public.save_journal_entry(p_company_id,p_entry);
  INSERT INTO public.audit_log(company_id,table_name,record_id,action,actor_id,actor_email,actor_name,old_data,new_data)
  VALUES(p_company_id,'journal_lines',eid,'update',auth.uid(),NULLIF(auth.jwt()->>'email',''),
    (SELECT COALESCE(raw_user_meta_data->>'full_name',email) FROM auth.users WHERE id=auth.uid() LIMIT 1),
    jsonb_build_object('entry',eid,'lines',old_rows),jsonb_build_object('entry',eid,'lines',r,'reason',reason));
  PERFORM set_config('oc.manual_voucher_edit','',true);
  PERFORM private.remember_request(p_company_id,'edit_manual_voucher',k,p_entry,r);
  RETURN r;
END $$;

ALTER TABLE public.factory_payments ADD COLUMN IF NOT EXISTS edit_version integer NOT NULL DEFAULT 1;
ALTER TABLE public.factory_payments ADD COLUMN IF NOT EXISTS edit_reason text NOT NULL DEFAULT '';
CREATE OR REPLACE FUNCTION private.bump_factory_payment_edit_version()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
  IF to_jsonb(NEW) IS DISTINCT FROM to_jsonb(OLD) THEN NEW.edit_version:=OLD.edit_version+1; END IF;
  RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS a05_payment_edit_version ON public.factory_payments;
CREATE TRIGGER a05_payment_edit_version BEFORE UPDATE ON public.factory_payments FOR EACH ROW EXECUTE FUNCTION private.bump_factory_payment_edit_version();

CREATE OR REPLACE FUNCTION public.edit_factory_payment(p_company_id uuid, p_record jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE h public.factory_payments%ROWTYPE; r jsonb; k text:=p_record->>'requestKey'; reason text:=trim(COALESCE(p_record->>'reason',''));
  d date:=NULLIF(p_record->>'payment_date','')::date; a numeric:=COALESCE((p_record->>'amount')::numeric,0);
BEGIN
  IF p_company_id IS NULL OR NOT private.has_factory_role(p_company_id,ARRAY['admin','accountant']) THEN RAISE EXCEPTION 'تعديل التحويل المعلق متاح لمدير المصنع أو المحاسب فقط'; END IF;
  PERFORM private.lock_company(p_company_id);
  IF k IS NULL OR trim(k)='' OR reason='' THEN RAISE EXCEPTION 'مفتاح الحفظ وسبب التعديل مطلوبان'; END IF;
  r:=private.request_result(p_company_id,'edit_factory_payment',k,p_record); IF r IS NOT NULL THEN RETURN r; END IF;
  SELECT * INTO h FROM public.factory_payments WHERE company_id=p_company_id AND id=(p_record->>'id')::uuid FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'التحويل غير موجود في هذا المصنع'; END IF;
  IF h.status<>'pending' THEN RAISE EXCEPTION 'التعديل متاح للتحويل المعلق فقط؛ لا يمكن تعديل تحويل تمت مراجعته'; END IF;
  IF h.edit_version IS DISTINCT FROM (p_record->>'expectedVersion')::integer THEN RAISE EXCEPTION 'التحويل اتغيّر بعد فتحه؛ حدّث البيانات وأعد المحاولة'; END IF;
  IF NOT private.finite_number(a) OR a<=0 OR a<>round(a,2) THEN RAISE EXCEPTION 'اكتب مبلغًا موجبًا صالحًا بدقة هللتين'; END IF;
  PERFORM private.assert_payment_edit_period(p_company_id,h.payment_date,d);
  IF NOT EXISTS(SELECT 1 FROM public.factory_customers WHERE company_id=p_company_id AND id=(p_record->>'customer_id')::uuid AND status='approved') THEN RAISE EXCEPTION 'اختر عميلًا مفعّلًا في هذا المصنع'; END IF;
  UPDATE public.factory_payments SET payment_date=d,amount=a,customer_id=(p_record->>'customer_id')::uuid,
    reference_no=trim(COALESCE(p_record->>'reference_no','')),notes=trim(COALESCE(p_record->>'notes','')),edit_reason=reason
  WHERE company_id=p_company_id AND id=h.id RETURNING * INTO h;
  r:=to_jsonb(h);
  PERFORM private.remember_request(p_company_id,'edit_factory_payment',k,p_record,r);
  RETURN r;
END $$;

CREATE OR REPLACE FUNCTION public.review_factory_payment_versioned(p_company_id uuid,p_payment_id uuid,p_decision text,p_reject_reason text,p_expected_version integer)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE h public.factory_payments%ROWTYPE;
BEGIN
  IF NOT private.has_factory_role(p_company_id,ARRAY['admin','accountant']) THEN RAISE EXCEPTION 'فقط مدير المصنع أو المحاسب يراجع التحويلات'; END IF;
  PERFORM private.lock_company(p_company_id);
  SELECT * INTO h FROM public.factory_payments WHERE company_id=p_company_id AND id=p_payment_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'التحويل غير موجود'; END IF;
  IF h.status='pending' AND h.edit_version IS DISTINCT FROM p_expected_version THEN RAISE EXCEPTION 'بيانات التحويل اتعدّلت؛ حدّث البيانات قبل اعتماد أو رفض المبلغ'; END IF;
  RETURN public.review_factory_payment(p_company_id,p_payment_id,p_decision,p_reject_reason);
END $$;

REVOKE ALL ON FUNCTION private.assert_payment_edit_period(uuid,date,date),private.manual_voucher_edit_context(uuid,text),private.bump_factory_payment_edit_version() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.edit_manual_voucher(uuid,jsonb),public.edit_factory_payment(uuid,jsonb),public.review_factory_payment_versioned(uuid,uuid,text,text,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.edit_manual_voucher(uuid,jsonb),public.edit_factory_payment(uuid,jsonb),public.review_factory_payment_versioned(uuid,uuid,text,text,integer) TO authenticated;
NOTIFY pgrst,'reload schema';
