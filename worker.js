/* Worker pages (loader.html / production.html): phone + password login, Arabic / Hindi / Urdu.
   window.WORKER_MODE = 'loader' | 'production' is set by the page before this file loads. */
const MODE = window.WORKER_MODE === 'production' ? 'production' : 'loader';
const ROLES = MODE === 'loader' ? ['loader', 'sales', 'admin'] : ['production', 'admin'];
const CFG = { url: 'https://mhexxfxebsbkffujhoqt.supabase.co', key: 'sb_publishable_zp5t5w_ya7DIJgF4hl8-xQ_lWY9zIGF' };
const sb = window.supabase ? window.supabase.createClient(CFG.url, CFG.key, { auth: { storageKey: 'oc_worker_auth', persistSession: true, autoRefreshToken: true, detectSessionInUrl: false } }) : null;

/* ---------------- translations ---------------- */
const T = {
  ar: {
    appLoader: 'شاشة الرافعة', appProd: 'شاشة الإنتاج', phone: 'رقم الجوال', password: 'كلمة المرور', login: 'تسجيل الدخول', forgot: 'نسيت كلمة المرور؟ تواصل مع المدير',
    logout: 'تسجيل الخروج', noAccess: 'هذا الحساب لا يملك صلاحية الدخول إلى هذه الشاشة', wrongLogin: 'رقم الجوال أو كلمة المرور غير صحيحة', loadFail: 'تعذّر تحميل البيانات', retry: 'إعادة المحاولة',
    notStaff: 'رقم الجوال غير مسجل كموظف، يرجى التواصل مع المدير',
    searchId: 'مثال: 12 أو C-0012', today: 'حجوزات اليوم', tomorrow: 'الغد', trailers: 'تريلات', trailer: 'تريلة', loaded: 'تم تحميل', remaining: 'المتبقي', late: 'متأخر',
    loadBtn: 'تحميل تريلة', noBookings: 'لا توجد حجوزات للتحميل', noBookingCust: 'لا يوجد حجز نشط لهذا العميل', loadedToday: 'ما تم تحميله اليوم', countTrailers: 'عدد التريلات',
    slip: 'رقم السند الورقي', plate: 'رقم اللوحة', driver: 'اسم السائق', done: 'تأكيد التحميل', back: 'رجوع', slipRequired: 'يرجى إدخال رقم السند الورقي', savedDN: 'تم تسجيل سند التسليم',
    loadFor: 'تحميل لـ', nothingYet: 'لا يوجد شيء بعد', refreshed: 'تم تحديث البيانات',
    newProd: 'تسجيل الإنتاج', date: 'التاريخ', product: 'المنتج', blocks: 'عدد البلوك المنتج', block: 'بلوكة', save: 'حفظ', materialsUsed: 'المواد التي ستُخصم تلقائياً',
    available: 'المتاح', noRecipe: 'لا توجد معادلة خلطة لهذا المنتج، وسيزيد المخزون فقط', todayProd: 'إنتاج اليوم', recent: 'آخر الإنتاج', noProd: 'لا يوجد إنتاج بعد',
    saved: 'تم تسجيل الإنتاج', del: 'حذف', confirmDel: 'هل تريد حذف هذا السجل؟ ستعود المواد إلى المخزون', deleted: 'تم الحذف', notEnough: 'رصيد المواد غير كافٍ', blocksRequired: 'يرجى إدخال عدد البلوك',
    stockShort: 'المخزون غير كافٍ لهذا التحميل', remOnly: 'المتبقي في هذا الحجز', close: 'إغلاق',
    enterId: 'أدخل الرقم التعريفي للعميل', show: 'عرض التريلات', notFound: 'لا يوجد عميل بهذا الرقم', change: 'عميل آخر', forDate: 'حجز بتاريخ'
  },
  hi: {
    appLoader: 'क्रेन / लोडिंग', appProd: 'उत्पादन', phone: 'मोबाइल नंबर', password: 'पासवर्ड', login: 'लॉग इन', forgot: 'पासवर्ड भूल गए? मैनेजर से बात करें',
    logout: 'लॉग आउट', noAccess: 'इस खाते को इस स्क्रीन की अनुमति नहीं है', wrongLogin: 'मोबाइल नंबर या पासवर्ड गलत है', loadFail: 'डेटा लोड नहीं हो सका', retry: 'फिर से कोशिश करें',
    searchId: 'जैसे 12 या C-0012', today: 'आज की बुकिंग', tomorrow: 'कल', trailers: 'ट्रेलर', trailer: 'ट्रेलर', loaded: 'लोड हुए', remaining: 'बाकी', late: 'देरी',
    loadBtn: 'ट्रेलर लोड करें', noBookings: 'लोड करने के लिए कोई बुकिंग नहीं', noBookingCust: 'इस ग्राहक की कोई चालू बुकिंग नहीं', loadedToday: 'आज लोड हुए', countTrailers: 'ट्रेलरों की संख्या',
    slip: 'पर्ची नंबर', plate: 'गाड़ी नंबर', driver: 'ड्राइवर का नाम', done: 'लोडिंग पूरी', back: 'वापस', slipRequired: 'पर्ची नंबर लिखें', savedDN: 'डिलीवरी नोट दर्ज हो गया',
    loadFor: 'लोडिंग:', nothingYet: 'अभी कुछ नहीं', refreshed: 'डेटा अपडेट हो गया',
    newProd: 'उत्पादन दर्ज करें', date: 'तारीख', product: 'उत्पाद', blocks: 'कितने ब्लॉक बने', block: 'ब्लॉक', save: 'सेव करें', materialsUsed: 'अपने आप घटने वाला माल',
    available: 'उपलब्ध', noRecipe: 'इस उत्पाद का मिक्स फ़ॉर्मूला नहीं है, सिर्फ़ स्टॉक बढ़ेगा', todayProd: 'आज का उत्पादन', recent: 'हाल का उत्पादन', noProd: 'अभी कोई उत्पादन नहीं',
    saved: 'उत्पादन दर्ज हो गया', del: 'हटाएं', confirmDel: 'यह रिकॉर्ड हटाएं? माल वापस स्टॉक में जाएगा', deleted: 'हटा दिया गया', notEnough: 'माल कम है', blocksRequired: 'ब्लॉक की संख्या लिखें',
    notStaff: 'यह मोबाइल नंबर कर्मचारी के रूप में दर्ज नहीं है, मैनेजर से संपर्क करें',
    stockShort: 'इस लोडिंग के लिए स्टॉक कम है', remOnly: 'इस बुकिंग में बाकी', close: 'बंद करें',
    enterId: 'ग्राहक का पहचान नंबर लिखें', show: 'ट्रेलर दिखाएं', notFound: 'इस नंबर का कोई ग्राहक नहीं', change: 'दूसरा ग्राहक', forDate: 'बुकिंग की तारीख'
  },
  ur: {
    appLoader: 'کرین / لوڈنگ', appProd: 'پیداوار', phone: 'موبائل نمبر', password: 'پاس ورڈ', login: 'لاگ ان', forgot: 'پاس ورڈ بھول گئے؟ مینیجر سے رابطہ کریں',
    logout: 'لاگ آؤٹ', noAccess: 'اس اکاؤنٹ کو اس اسکرین کی اجازت نہیں ہے', wrongLogin: 'موبائل نمبر یا پاس ورڈ غلط ہے', loadFail: 'ڈیٹا لوڈ نہیں ہو سکا', retry: 'دوبارہ کوشش کریں',
    searchId: 'مثلاً 12 یا C-0012', today: 'آج کی بکنگ', tomorrow: 'کل', trailers: 'ٹریلر', trailer: 'ٹریلر', loaded: 'لوڈ ہوئے', remaining: 'باقی', late: 'تاخیر',
    loadBtn: 'ٹریلر لوڈ کریں', noBookings: 'لوڈ کرنے کے لیے کوئی بکنگ نہیں', noBookingCust: 'اس کسٹمر کی کوئی فعال بکنگ نہیں', loadedToday: 'آج لوڈ ہوئے', countTrailers: 'ٹریلرز کی تعداد',
    slip: 'پرچی نمبر', plate: 'گاڑی نمبر', driver: 'ڈرائیور کا نام', done: 'لوڈنگ مکمل', back: 'واپس', slipRequired: 'پرچی نمبر لکھیں', savedDN: 'ڈلیوری نوٹ درج ہو گیا',
    loadFor: 'لوڈنگ:', nothingYet: 'ابھی کچھ نہیں', refreshed: 'ڈیٹا اپ ڈیٹ ہو گیا',
    newProd: 'پیداوار درج کریں', date: 'تاریخ', product: 'پروڈکٹ', blocks: 'کتنے بلاک بنے', block: 'بلاک', save: 'محفوظ کریں', materialsUsed: 'خود بخود کم ہونے والا مال',
    available: 'دستیاب', noRecipe: 'اس پروڈکٹ کا مکس فارمولا نہیں ہے، صرف اسٹاک بڑھے گا', todayProd: 'آج کی پیداوار', recent: 'حالیہ پیداوار', noProd: 'ابھی کوئی پیداوار نہیں',
    saved: 'پیداوار درج ہو گئی', del: 'حذف کریں', confirmDel: 'یہ ریکارڈ حذف کریں؟ مال واپس اسٹاک میں جائے گا', deleted: 'حذف ہو گیا', notEnough: 'مال کم ہے', blocksRequired: 'بلاک کی تعداد لکھیں',
    notStaff: 'یہ موبائل نمبر ملازم کے طور پر درج نہیں ہے، مینیجر سے رابطہ کریں',
    stockShort: 'اس لوڈنگ کے لیے اسٹاک کم ہے', remOnly: 'اس بکنگ میں باقی', close: 'بند کریں',
    enterId: 'کسٹمر کا شناختی نمبر لکھیں', show: 'ٹریلر دکھائیں', notFound: 'اس نمبر کا کوئی کسٹمر نہیں', change: 'دوسرا کسٹمر', forDate: 'بکنگ کی تاریخ'
  }
};
const MAT_WORDS = [
  ['أسمنت', { hi: 'सीमेंट', ur: 'سیمنٹ' }], ['اسمنت', { hi: 'सीमेंट', ur: 'سیمنٹ' }], ['رمل', { hi: 'रेत', ur: 'ریت' }], ['بحص', { hi: 'गिट्टी', ur: 'بجری' }],
  ['حصى', { hi: 'गिट्टी', ur: 'بجری' }], ['مياه', { hi: 'पानी', ur: 'پانی' }], ['ماء', { hi: 'पानी', ur: 'پانی' }], ['إضافات', { hi: 'एडिटिव', ur: 'ایڈیٹو' }]
];
const UNIT_WORDS = { 'طن': { hi: 'टन', ur: 'ٹن' }, 'كيس': { hi: 'बोरी', ur: 'بوری' }, 'لتر': { hi: 'लीटर', ur: 'لیٹر' }, 'كجم': { hi: 'किलो', ur: 'کلو' } };
let LANG = localStorage.getItem('oc_w_lang') || 'ar';
if (!T[LANG]) LANG = 'ar';
const t = k => (T[LANG] && T[LANG][k]) || T.ar[k] || k;
const westDigits = s => String(s ?? '').replace(/[٠-٩]/g, d => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/[۰-۹]/g, d => '۰۱۲۳۴۵۶۷۸۹'.indexOf(d));
const matName = n => { if (LANG === 'ar') return n; const hit = MAT_WORDS.find(([w]) => String(n).includes(w)); return hit ? `${hit[1][LANG]} (${n})` : n; };
const unitName = u => (LANG !== 'ar' && UNIT_WORDS[u] ? UNIT_WORDS[u][LANG] : u);
function applyLang() {
  document.documentElement.lang = LANG; document.documentElement.dir = LANG === 'hi' ? 'ltr' : 'rtl';
  document.body.className = LANG; document.title = MODE === 'loader' ? t('appLoader') : t('appProd');
}
function trErr(m) {
  m = String(m || '').replace(/^.*?ERROR:\s*/, '');
  if (/غير مصرح/.test(m)) return t('noAccess');
  if (/المخزون الفعلي/.test(m)) return t('stockShort') + ' — ' + westDigits(m.replace(/\D+/g, ' ').trim());
  if (/المتبقي في هذا الحجز/.test(m)) return t('remOnly') + ': ' + westDigits((m.match(/\d+/) || [''])[0]);
  if (/غير كافي للإنتاج/.test(m)) return LANG === 'ar' ? m.replace('غير كافي', 'غير كافٍ') : t('notEnough') + ' — ' + m;
  if (/رقم السند/.test(m)) return t('slipRequired');
  if (/كمية البلوك/.test(m)) return t('blocksRequired');
  if (/مكتمل أو ملغي/.test(m)) return LANG === 'ar' ? 'هذا الحجز مكتمل أو ملغى' : m;
  return m;
}

/* ---------------- helpers ---------------- */
const $ = s => document.querySelector(s);
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const N = v => Number(v) || 0;
const fmt0 = v => Math.round(N(v)).toLocaleString('en-US');
const fmt2 = v => N(v).toLocaleString('en-US', { maximumFractionDigits: 2 });
const num = v => `<bdi class="num">${v}</bdi>`;
const pad4 = n => String(n).padStart(4, '0');
const isoOf = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
const todayIso = () => isoOf(new Date());
const addDays = (iso, n) => { const d = new Date(iso + 'T12:00:00'); d.setDate(d.getDate() + n); return isoOf(d); };
const dm = s => s ? `${s.slice(8, 10)}/${s.slice(5, 7)}` : '';
const IC = {
  truck: '<path d="M2 6h11v10H2zM13 10h4l4 4v2h-8z"/><circle cx="6" cy="18" r="2"/><circle cx="17" cy="18" r="2"/>',
  layers: '<path d="M12 3l9 5-9 5-9-5z"/><path d="M3 13l9 5 9-5"/>', check: '<path d="M5 13l4 4L19 7"/>', search: '<circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/>',
  out: '<path d="M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10"/>', refresh: '<path d="M20 11a8 8 0 1 0-2.3 5.7M20 4v7h-7"/>', trash: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>'
};
const ic = n => `<svg class="i" viewBox="0 0 24 24">${IC[n] || ''}</svg>`;
function toast(m) { const el = $('#toast'); el.textContent = m; el.hidden = false; clearTimeout(toast._t); toast._t = setTimeout(() => (el.hidden = true), 3200); }
function busy(btn) { const o = btn.innerHTML; btn.disabled = true; btn.innerHTML = '<span class="spin" style="width:22px;height:22px;margin:0;border-color:rgba(255,255,255,.3);border-top-color:#fff"></span>'; return () => { btn.disabled = false; btn.innerHTML = o; }; }
function sheet(html) { const s = $('#sheet'); s.hidden = false; s.innerHTML = `<div class="sheet-bg" id="sbg"><div class="sheet">${html}</div></div>`; $('#sbg').onclick = e => { if (e.target.id === 'sbg') closeSheet(); }; s.querySelectorAll('[data-close]').forEach(b => (b.onclick = closeSheet)); }
function closeSheet() { $('#sheet').hidden = true; $('#sheet').innerHTML = ''; }
const langPills = () => `<div class="langs">${[['ar', 'عربي'], ['hi', 'हिन्दी'], ['ur', 'اردو']].map(([k, l]) => `<button data-lang="${k}" class="${LANG === k ? 'on' : ''}">${l}</button>`).join('')}</div>`;
function wireLang(rerender) { document.querySelectorAll('[data-lang]').forEach(b => (b.onclick = () => { LANG = b.dataset.lang; localStorage.setItem('oc_w_lang', LANG); applyLang(); rerender(); })); }

/* ---------------- state + auth ---------------- */
const W = { me: null, co: null, d: null, q: '', cust: null, prod: null };
function renderLogin(msg) {
  applyLang();
  $('#app').innerHTML = `<div class="auth">${langPills()}
    <div class="logo">${ic(MODE === 'loader' ? 'truck' : 'layers')}</div>
    <h1>${MODE === 'loader' ? t('appLoader') : t('appProd')}</h1>
    <form class="card" id="lf">
      <label class="fld">${t('phone')}<input name="phone" type="tel" inputmode="tel" dir="ltr" placeholder="05xxxxxxxx" autocomplete="username" required></label>
      <label class="fld">${t('password')}<input name="pw" type="password" dir="ltr" autocomplete="current-password" required></label>
      <button class="btn" id="lgo">${t('login')}</button>
      <div class="err" id="lerr">${esc(msg || '')}</div>
      <div class="muted" style="text-align:center;font-size:13px">${t('forgot')}</div>
    </form></div>`;
  wireLang(() => renderLogin());
  $('#lf').onsubmit = async e => {
    e.preventDefault();
    const f = e.target.elements, done = busy($('#lgo'));
    try {
      if (!sb) throw new Error(t('loadFail'));
      const { data, error } = await sb.functions.invoke('portal-auth', { body: { action: 'staff_login', phone: f.phone.value, password: f.pw.value } });
      if (error) {
        let m = error.message;
        try { const j = await error.context.json(); m = j.error || m; } catch (_) {}
        throw new Error(/كثيرة|انتظر/.test(m) ? m : t('wrongLogin'));
      }
      if (!data || !data.session) throw new Error(t('wrongLogin'));
      const r = await sb.auth.setSession(data.session);
      if (r.error) throw new Error(t('wrongLogin'));
      await boot();
    } catch (x) { done(); $('#lerr').textContent = x.message; }
  };
}
let _rtCh = null, _rtTimer = null;
function stopRealtime() { if (_rtCh && sb) { try { sb.removeChannel(_rtCh); } catch (_) {} _rtCh = null; } clearTimeout(_rtTimer); }
function startRealtime() {
  stopRealtime();
  if (!sb || !W.co || !W.co.id) return;
  const cid = W.co.id;
  const onChange = () => {
    if (document.visibilityState !== 'visible' || !$('#sheet').hidden) return;
    clearTimeout(_rtTimer);
    _rtTimer = setTimeout(() => { reload().then(render).catch(() => {}); }, 600);
  };
  const tables = MODE === 'loader' ? ['factory_bookings', 'factory_loadings'] : ['factory_production', 'factory_purchases'];
  let ch = sb.channel('oc-worker-' + MODE + '-' + cid);
  tables.forEach(tb => {
    ch = ch.on('postgres_changes', { event: '*', schema: 'public', table: tb, filter: 'company_id=eq.' + cid }, onChange);
  });
  _rtCh = ch.subscribe();
}
async function logout() { stopRealtime(); try { await sb.auth.signOut(); } catch (_) {} W.me = null; renderLogin(); }

async function boot() {
  applyLang();
  $('#app').innerHTML = '<div class="spin"></div>';
  const { data: { session } } = await sb.auth.getSession();
  if (!session) return renderLogin();
  const uid = session.user.id;
  const { data: mems, error } = await sb.from('company_members').select('company_id, role, full_name, email').eq('user_id', uid);
  if (error) return renderFail(error.message);
  const mine = (mems || []).filter(m => ROLES.includes(m.role));
  if (!mine.length) { await sb.auth.signOut(); return renderLogin(t('noAccess')); }
  W.me = mine[0];
  const { data: co } = await sb.from('companies').select('id, name').eq('id', W.me.company_id).maybeSingle();
  W.co = co || { id: W.me.company_id, name: '' };
  await reload();
  render();
  startRealtime();
  if (MODE === 'loader' && !boot._timer) boot._timer = setInterval(() => { if (document.visibilityState === 'visible' && W.d && $('#sheet').hidden) reload().then(render).catch(() => {}); }, 60000);
}
function renderFail(m) {
  $('#app').innerHTML = `<div class="card" style="margin-top:40px;text-align:center"><h3>${t('loadFail')}</h3><p class="muted">${esc(m)}</p><button class="btn" id="rt">${t('retry')}</button><button class="btn light" id="lo" style="margin-top:10px">${t('logout')}</button></div>`;
  $('#rt').onclick = boot; $('#lo').onclick = logout;
}
async function reload() {
  const cid = W.co.id, q = (tb, cols) => sb.from(tb).select(cols).eq('company_id', cid);
  if (MODE === 'loader') {
    const today = todayIso();
    const r = await Promise.all([
      q('factory_bookings', '*').eq('status', 'active').order('booking_date').order('no'),
      q('factory_customers', 'id, code, company_name'), q('factory_products', 'id, name, size_label'),
      q('factory_loadings', 'id, no, customer_id, product_id, trailers_count, paper_slip_no, truck_plate, loading_date').eq('loading_date', today).order('no', { ascending: false })
    ]);
    const bad = r.find(x => x.error); if (bad) throw new Error(bad.error.message);
    W.d = { bookings: r[0].data, customers: r[1].data, products: r[2].data, loads: r[3].data };
  } else {
    const r = await Promise.all([
      q('factory_products', '*').eq('is_active', true).order('sort_order'), q('factory_materials', '*').order('sort_order'), sb.from('factory_recipes').select('*').eq('company_id', cid),
      q('factory_purchases', 'material_id, qty'), q('factory_production', '*').order('date', { ascending: false }).order('no', { ascending: false })
    ]);
    const bad = r.find(x => x.error); if (bad) throw new Error(bad.error.message);
    W.d = { products: r[0].data, materials: r[1].data, recipes: r[2].data, purchases: r[3].data, production: r[4].data };
  }
}
function header() {
  return `<div class="top"><div class="who"><span class="ava">${esc((W.me.full_name || '?').trim().charAt(0))}</span><div><b>${esc(W.me.full_name || '')}</b><span>${esc(W.co.name)} · ${MODE === 'loader' ? t('appLoader') : t('appProd')}</span></div></div>
    <div class="tools"><button class="ibtn" id="rf" title="${t('refreshed')}">${ic('refresh')}</button><button class="ibtn" id="lo" title="${t('logout')}">${ic('out')}</button></div></div>
    <div style="margin-bottom:14px">${langPills()}</div>`;
}
function wireHeader() {
  $('#lo').onclick = logout;
  $('#rf').onclick = async () => { try { await reload(); render(); toast(t('refreshed')); } catch (e) { toast(trErr(e.message)); } };
  wireLang(render);
}
function render() { applyLang(); MODE === 'loader' ? renderLoader() : renderProd(); }

/* ---------------- LOADER ---------------- */
const custOf = id => (W.d.customers || []).find(c => c.id === id) || {};
const prodOf = id => (W.d.products || []).find(p => p.id === id) || {};
const sizeOf = p => westDigits(p.size_label || p.name || '');
function findCustomer(raw) {
  const q = westDigits(raw).trim().toUpperCase().replace(/\s/g, '');
  if (!q) return null;
  const qn = q.replace(/\D/g, '').replace(/^0+/, '');
  return (W.d.customers || []).find(c => { const code = String(c.code || '').toUpperCase(); return code === q || (qn && code.replace(/\D/g, '').replace(/^0+/, '') === qn); }) || null;
}
function renderLoader() {
  const today = todayIso(), c = W.cust ? custOf(W.cust) : null;
  const list = c ? (W.d.bookings || []).filter(b => b.customer_id === c.id) : [];
  const loads = c ? (W.d.loads || []).filter(l => l.customer_id === c.id) : [];
  $('#app').innerHTML = `${header()}
    ${c ? `<div class="bk" style="grid-template-columns:1fr auto;align-items:center"><div class="bk-top"><span class="cid ltr">${esc(c.code)}</span><b>${esc(c.company_name)}</b></div>
        <button class="btn light" id="chg" style="min-height:48px;width:auto;padding:0 16px">${t('change')}</button></div>
      ${list.map(b => { const p = prodOf(b.product_id), rem = N(b.trailers_booked) - N(b.trailers_loaded);
        return `<div class="bk"><div class="bk-mid"><b>${num(b.trailers_booked)} ${t('trailers')} ${num(esc(sizeOf(p)))}</b> — ${t('loaded')} ${num(b.trailers_loaded)} — <span class="rem">${t('remaining')} ${num(rem)}</span>
          ${b.booking_date < today ? `<span class="tag">${t('late')} ${num(dm(b.booking_date))}</span>` : b.booking_date > today ? `<span class="tag">${t('forDate')} ${num(dm(b.booking_date))}</span>` : ''}</div>
          <div class="dots">${Array.from({ length: N(b.trailers_booked) }, (_, i) => `<span class="${i < N(b.trailers_loaded) ? 'on' : ''}"></span>`).join('')}</div>
          <button class="load" data-load="${b.id}">${ic('truck')} ${t('loadBtn')}</button></div>`; }).join('') || `<div class="empty">${t('noBookingCust')}</div>`}`
    : `<form id="idf" class="card" style="text-align:center"><h3>${t('enterId')}</h3>
        <label class="search" style="margin-bottom:10px">${ic('search')}<input id="q" placeholder="${t('searchId')}" value="${esc(W.q)}" autocomplete="off" inputmode="numeric" dir="ltr"></label>
        <button class="btn" id="go">${ic('truck')} ${t('show')}</button><div class="err" id="qerr"></div></form>`}
    ${c ? `<h3 class="h">${t('loadedToday')} (${num(loads.reduce((s, l) => s + N(l.trailers_count), 0))} ${t('trailer')})</h3>
    ${loads.map(l => `<div class="li"><span class="ic">${ic('check')}</span><div style="min-width:0"><div class="tt">${esc(custOf(l.customer_id).company_name || '')} <span class="ltr muted">${esc(custOf(l.customer_id).code || '')}</span></div><div class="ss">${num(esc(sizeOf(prodOf(l.product_id))))} · ${num(l.trailers_count)} ${t('trailer')} · ${t('plate')} ${esc(l.truck_plate || '—')} · ${t('slip')} ${num(esc(l.paper_slip_no))}</div></div><div class="am ltr">DN-${pad4(l.no)}</div></div>`).join('') || `<div class="empty">${t('nothingYet')}</div>`}` : ''}`;
  wireHeader();
  if ($('#idf')) {
    const inp = $('#q');
    setTimeout(() => inp.focus(), 60);
    inp.oninput = () => { W.q = inp.value; $('#qerr').textContent = ''; };
    $('#idf').onsubmit = e => {
      e.preventDefault();
      const found = findCustomer(inp.value);
      if (!found) { $('#qerr').textContent = t('notFound'); return; }
      W.cust = found.id; W.q = ''; renderLoader();
    };
  }
  if ($('#chg')) $('#chg').onclick = () => { W.cust = null; W.q = ''; renderLoader(); };
  document.querySelectorAll('[data-load]').forEach(b => (b.onclick = () => openLoad(b.dataset.load)));
}
function openLoad(id) {
  const b = (W.d.bookings || []).find(x => x.id === id); if (!b) return;
  const c = custOf(b.customer_id), p = prodOf(b.product_id), rem = N(b.trailers_booked) - N(b.trailers_loaded);
  sheet(`<h3>${t('loadFor')} ${esc(c.company_name || '')} <span class="ltr muted">${esc(c.code || '')}</span></h3>
    <div class="bk-mid" style="margin-bottom:12px">${num(esc(sizeOf(p)))} — ${t('remaining')} <b>${num(rem)}</b></div>
    <form id="lfm">
      <label class="fld">${t('countTrailers')}<div class="stepper"><button type="button" data-st="-1">−</button><input name="n" type="number" value="1" min="1" max="${rem}" readonly><button type="button" data-st="1">+</button></div></label>
      <label class="fld">${t('slip')} *<input name="slip" inputmode="numeric" dir="ltr" autocomplete="off" required></label>
      <label class="fld">${t('plate')}<input name="plate" autocomplete="off"></label>
      <label class="fld">${t('driver')}<input name="driver" autocomplete="off"></label>
    </form>
    <div class="err" id="serr"></div>
    <button class="btn green" id="ok">${ic('check')} ${t('done')}</button>
    <button class="btn light" data-close style="margin-top:10px">${t('back')}</button>`);
  const f = $('#lfm');
  f.querySelectorAll('[data-st]').forEach(x => (x.onclick = () => { f.elements.n.value = Math.max(1, Math.min(rem, N(f.elements.n.value) + N(x.dataset.st))); }));
  setTimeout(() => f.elements.slip.focus(), 80);
  $('#ok').onclick = async () => {
    const slip = westDigits(f.elements.slip.value).trim();
    if (!slip) return ($('#serr').textContent = t('slipRequired'));
    const done = busy($('#ok'));
    try {
      const { data, error } = await sb.rpc('record_factory_loading', { p_company_id: W.co.id, p_booking_id: b.id, p_trailers: N(f.elements.n.value), p_paper_slip_no: slip,
        p_truck_plate: westDigits(f.elements.plate.value).trim(), p_driver_name: f.elements.driver.value.trim(), p_loading_date: todayIso(), p_notes: '' });
      if (error) throw new Error(error.message);
      closeSheet();
      await reload(); render();
      toast(`${t('savedDN')} DN-${pad4(data && data.loading ? data.loading.no : 0)} ✓`);
    } catch (e) { done(); $('#serr').textContent = trErr(e.message); }
  };
}

/* ---------------- PRODUCTION ---------------- */
function matBal(m) {
  const pur = (W.d.purchases || []).filter(x => x.material_id === m.id).reduce((s, x) => s + N(x.qty), 0);
  const used = (W.d.production || []).reduce((s, p) => s + (p.consumed_materials || []).filter(c => c.material_id === m.id).reduce((a, c) => a + N(c.qty), 0), 0);
  return N(m.opening_qty) + pur - used;
}
function renderProd() {
  const prods = W.d.products || [], today = todayIso();
  if (!W.prod || !prods.find(p => p.id === W.prod.pid)) W.prod = { pid: (prods[0] || {}).id, n: '', date: today };
  const S = W.prod, p = prods.find(x => x.id === S.pid) || {};
  const todayRows = (W.d.production || []).filter(x => x.date === today);
  const recent = (W.d.production || []).slice(0, 15);
  $('#app').innerHTML = `${header()}
    <div class="big"><div class="k">${t('todayProd')}</div><div class="v">${num(fmt0(todayRows.reduce((s, x) => s + N(x.blocks_produced), 0)))}</div><div class="k">${t('block')}</div></div>
    <div class="card"><h3>${t('newProd')}</h3>
      <div class="fld">${t('product')}</div>
      <div class="prods">${prods.map(x => `<button class="prod ${x.id === S.pid ? 'on' : ''}" data-p="${x.id}"><b class="ltr">${esc(sizeOf(x))}</b>${LANG === 'ar' ? `<span>${esc(x.name)}</span>` : ''}</button>`).join('')}</div>
      <label class="fld">${t('blocks')} *<input id="pn" type="number" inputmode="numeric" min="1" step="1" dir="ltr" value="${esc(S.n)}" placeholder="0"></label>
      <label class="fld">${t('date')}<input id="pd" type="date" value="${esc(S.date)}"></label>
      <div id="prev"></div>
      <div class="err" id="perr"></div>
      <button class="btn" id="psave">${ic('check')} ${t('save')}</button></div>
    <h3 class="h">${t('recent')}</h3>
    ${recent.map(r => { const pr = prods.find(x => x.id === r.product_id) || {}; return `<div class="li"><span class="ic">${ic('layers')}</span><div style="min-width:0"><div class="tt">${num(fmt0(r.blocks_produced))} ${t('block')} · ${num(esc(sizeOf(pr)))}</div><div class="ss">${num(dm(r.date))} · ${(r.consumed_materials || []).map(c => `${esc(matName(c.name))} ${num(fmt2(c.qty))} ${esc(unitName(c.unit))}`).join(' · ')}</div></div>${r.date === today ? `<button class="ibtn" data-del="${r.id}" title="${t('del')}" style="width:40px;height:40px;margin-inline-start:auto">${ic('trash')}</button>` : ''}</div>`; }).join('') || `<div class="empty">${t('noProd')}</div>`}`;
  wireHeader();
  const prev = () => {
    const n = N(westDigits($('#pn').value)), rec = (W.d.recipes || []).filter(r => r.product_id === p.id && N(r.qty_per_batch) > 0);
    if (!rec.length) { $('#prev').innerHTML = `<div class="muted" style="font-size:13px;margin-bottom:10px">${t('noRecipe')}</div>`; return; }
    $('#prev').innerHTML = `<div class="fld">${t('materialsUsed')}</div>` + rec.map(r => {
      const m = (W.d.materials || []).find(x => x.id === r.material_id) || {}, need = n / (N(p.recipe_batch_blocks) || 1) * N(r.qty_per_batch), bal = matBal(m);
      return `<div class="mat ${need > bal + 0.001 ? 'bad' : ''}"><span>${esc(matName(m.name))}</span><span>${num(fmt2(need))} ${esc(unitName(m.unit))}</span><span class="muted">${t('available')} ${num(fmt2(bal))}</span></div>`;
    }).join('') + '<div style="height:12px"></div>';
  };
  prev();
  $('#pn').oninput = () => { S.n = $('#pn').value; prev(); };
  $('#pd').onchange = () => (S.date = $('#pd').value);
  document.querySelectorAll('[data-p]').forEach(b => (b.onclick = () => { S.pid = b.dataset.p; S.n = $('#pn').value; renderProd(); }));
  $('#psave').onclick = async () => {
    const n = N(westDigits($('#pn').value));
    if (!Number.isFinite(n) || !(n > 0)) return ($('#perr').textContent = t('blocksRequired'));
    const companyId = W.co.id, record = { product_id: S.pid, blocks_produced: n, date: $('#pd').value || today, notes: '' };
    const payload = JSON.stringify({ companyId, record });
    if (!W._productionRequest || W._productionRequest.payload !== payload) W._productionRequest = { payload, key: crypto.randomUUID() };
    record.requestKey = W._productionRequest.key;
    const done = busy($('#psave'));
    let saved = false;
    try {
      const { data, error } = await sb.rpc('save_factory_production', { p_company_id: companyId, p_record: record });
      if (error) throw new Error(error.message);
      if (!data || !data.id) throw new Error('تعذر تأكيد الحفظ؛ حدّث البيانات قبل إعادة المحاولة');
      saved = true; W._productionRequest = null;
      if (W.co.id !== companyId) throw new Error('تم الحفظ للمصنع الأصلي؛ حدّث بياناته');
      S.n = ''; await reload(); render(); toast(t('saved') + ' ✓');
    } catch (e) { done(); const err = $('#perr'); if (err) err.textContent = saved ? 'تم حفظ الإنتاج؛ تحديث الشاشة تعذر، حدّث الصفحة ولا تعيد التسجيل' : trErr(e.message); }
  };
  document.querySelectorAll('[data-del]').forEach(b => (b.onclick = async () => {
    if (!confirm(t('confirmDel'))) return;
    const { error } = await sb.rpc('delete_factory_production', { p_company_id: W.co.id, p_id: b.dataset.del });
    if (error) return toast(trErr(error.message));
    await reload(); render(); toast(t('deleted'));
  }));
}

/* ---------------- start ---------------- */
(async () => {
  applyLang();
  if (window.__WORKER_MOCK__) { Object.assign(W, window.__WORKER_MOCK__); return render(); }
  if (!sb) return renderLogin(t('loadFail'));
  try { await boot(); } catch (e) { renderFail(e.message); }
})();
