(function(){
  const SUPABASE_URL = 'https://zfsyercnjiaieofypazx.supabase.co';
  const SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inpmc3llcmNuamlhaWVvZnlwYXp4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc3ODY5MTQsImV4cCI6MjExMzM2MjkxNH0.WhXOxau_rOygAJ_OGNf3iixGzY2dbIbYG-DoT86gwFU';
  const DEFAULT_NAME = 'Ateliê Aurora';
  const ORIGINAL_TITLE = document.title;
  const DESCRIPTION = document.querySelector('meta[name="description"]');
  const ORIGINAL_DESCRIPTION = DESCRIPTION ? DESCRIPTION.content : '';

  function applyBranding(settings){
    const name = String(settings.nome_atelie || DEFAULT_NAME).trim() || DEFAULT_NAME;
    const logo = settings.logo_data_url || '';
    const whatsapp = String(settings.whatsapp_telefone || '').replace(/\D/g, '');
    document.querySelectorAll('.brand, .login-brand').forEach(brand=>{
      const seal = brand.querySelector('.seal');
      if (!seal) return;
      if (logo){
        const image = document.createElement('img');
        image.className = 'brand-logo';
        image.src = logo;
        image.alt = '';
        seal.replaceChildren(image);
        brand.classList.add('has-logo');
      }else{
        seal.textContent = name.charAt(0).toUpperCase();
        brand.classList.remove('has-logo');
      }

      const textNode = Array.from(brand.childNodes).find(node => node.nodeType === Node.TEXT_NODE);
      const bold = brand.querySelector('b');
      const parts = name.split(/\s+/).filter(Boolean);
      if (textNode) textNode.textContent = parts.length > 1 ? ' ' + parts[0].toUpperCase() + ' ' : ' ';
      if (bold) bold.textContent = (parts.length > 1 ? parts.slice(1) : parts).join(' ').toUpperCase();
      brand.setAttribute('aria-label', name + ', início');
    });

    document.querySelectorAll('[data-brand-copyright]').forEach(element=>{
      element.textContent = '© 2026 ' + name;
    });
    document.querySelectorAll('[data-brand-whatsapp]').forEach(link=>{
      if (whatsapp.length < 8 || whatsapp.length > 15){
        link.hidden = true;
        return;
      }
      link.href = 'https://wa.me/' + whatsapp + '?text=' + encodeURIComponent('Olá, ' + name + '! Tenho uma dúvida sobre os serviços.');
      link.hidden = false;
    });
    document.querySelectorAll('[data-brand-whatsapp-unavailable]').forEach(message=>{
      message.hidden = whatsapp.length >= 8 && whatsapp.length <= 15;
    });
    document.querySelectorAll('.login-art-panel').forEach(panel=>{
      panel.setAttribute('aria-label', name);
    });
    if (DESCRIPTION) DESCRIPTION.content = ORIGINAL_DESCRIPTION.replace(DEFAULT_NAME, name);
    document.title = ORIGINAL_TITLE.replace(DEFAULT_NAME, name);
  }

  window.atelieBranding = { apply: applyBranding };
  fetch(SUPABASE_URL + '/rest/v1/agendamento_configuracoes?select=nome_atelie,logo_data_url,whatsapp_telefone&id=eq.site&limit=1', {
    headers: {
      apikey: SUPABASE_ANON_KEY,
      Authorization: 'Bearer ' + SUPABASE_ANON_KEY,
    },
  }).then(response=>{
    if (!response.ok) throw new Error('Supabase ' + response.status);
    return response.json();
  }).then(rows=>{
    if (rows && rows.length) applyBranding(rows[0]);
  }).catch(error=>{
    console.error('Não foi possível carregar a identidade do site:', error);
  });
})();
