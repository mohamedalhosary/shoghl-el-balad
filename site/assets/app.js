(function () {
  const cfg = window.__SB || {};
  const base = (cfg.url || '').replace(/\/$/, '');
  const key = cfg.key || '';
  const H = () => ({ apikey: key, Authorization: 'Bearer ' + key });

  async function get(path) {
    if (!base || !key) throw new Error('الإعدادات مش محمّلة');
    const r = await fetch(base + path, { headers: H() });
    if (!r.ok) throw new Error('تعذر تحميل المحتوى (' + r.status + ')');
    return r.json();
  }

  window.legal = {
    async page(slug) {
      const rows = await get('/rest/v1/svc_cms_pages?slug=eq.' + encodeURIComponent(slug) +
        '&status=eq.published&select=title_ar,body,updated_at&limit=1');
      return rows && rows[0] ? rows[0] : null;
    },
    async faqs() {
      const rows = await get('/rest/v1/svc_faqs?is_active=eq.true&is_test=eq.false&select=question_ar,answer_ar,category,sort&order=sort.asc');
      return rows || [];
    },
    async settings() {
      const rows = await get('/rest/v1/svc_public_settings?select=*&limit=1');
      return rows && rows[0] ? rows[0] : {};
    },
    async requestDeletion(phone, note) {
      const r = await fetch(base + '/rest/v1/rpc/svc_deletion_request_public', {
        method: 'POST',
        headers: Object.assign({ 'content-type': 'application/json' }, H()),
        body: JSON.stringify({ p_phone: phone, p_note: note || null })
      });
      const body = await r.json().catch(function () { return {}; });
      return { ok: r.ok, body: body };
    },
    esc(s) {
      return String(s == null ? '' : s).replace(/[&<>"]/g, function (c) {
        return ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c];
      });
    },
    fmtDate(iso) {
      if (!iso) return '';
      try { return new Date(iso).toLocaleDateString('ar-EG', { year: 'numeric', month: 'long', day: 'numeric' }); }
      catch (e) { return ''; }
    }
  };

  window.renderPage = async function (slug) {
    const box = document.getElementById('content');
    try {
      const p = await legal.page(slug);
      if (!p) { box.innerHTML = '<p class="muted">المحتوى غير متاح حاليًا.</p>'; return; }
      document.title = p.title_ar + ' — شغل البلد';
      document.getElementById('title').textContent = p.title_ar;
      const upd = legal.fmtDate(p.updated_at);
      const updBox = document.getElementById('updated');
      if (upd && !/آخر تحديث/.test(p.body || '')) updBox.textContent = 'آخر تحديث: ' + upd;
      else updBox.textContent = '';
      box.innerHTML = '<div class="pre">' + legal.esc(p.body) + '</div>';
    } catch (e) {
      box.innerHTML = '<p class="muted">' + legal.esc(e.message) + '</p>';
    }
  };

  window.renderContact = async function () {
    const box = document.getElementById('contact');
    if (!box) return;
    try {
      const s = await legal.settings();
      const items = [];
      if (s.contact_email) items.push('البريد الإلكتروني: <a href="mailto:' + legal.esc(s.contact_email) + '">' + legal.esc(s.contact_email) + '</a>');
      if (s.support_phone) items.push('الهاتف: ' + legal.esc(s.support_phone));
      if (s.contact_whatsapp) items.push('واتساب: ' + legal.esc(s.contact_whatsapp));
      if (s.contact_address) items.push('العنوان: ' + legal.esc(s.contact_address));
      box.innerHTML = items.length ? items.join('<br>') : '<span class="muted">بيانات التواصل هتتضاف قريب.</span>';
    } catch (e) { box.innerHTML = '<span class="muted">—</span>'; }
  };
})();
