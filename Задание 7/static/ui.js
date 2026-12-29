const byId = id => document.getElementById(id);
byId('show')?.addEventListener('click', event => {
  const field = byId('password');
  field.type = field.type === 'password' ? 'text' : 'password';
  event.currentTarget.setAttribute('aria-label', field.type === 'password' ? 'Показать пароль' : 'Скрыть пароль');
});
byId('menu')?.addEventListener('click', () => byId('nav').classList.toggle('open'));
byId('print')?.addEventListener('click', () => window.print());
document.querySelectorAll('form[data-confirm]').forEach(form => form.addEventListener('submit', event => {
  if (!confirm(form.dataset.confirm)) event.preventDefault();
}));
document.querySelectorAll('tr[data-href]').forEach(row => row.addEventListener('click', event => {
  if (!event.target.closest('a,button') && !window.getSelection().toString()) location.href = row.dataset.href;
}));

// Сохраняем исходный select для отправки идентификатора и работы без JS.
function searchable(select) {
  const wrap = document.createElement('div');
  wrap.className = 'picker';
  const input = document.createElement('input');
  input.type = 'search';
  input.autocomplete = 'off';
  input.placeholder = select.required ? 'Начните вводить для поиска' : 'Все';
  input.required = select.required;
  input.id = select.id;
  select.removeAttribute('id');
  select.required = false;
  select.hidden = true;
  const list = document.createElement('div');
  list.className = 'matches';
  list.id = input.id + '-list';
  input.setAttribute('role','combobox');
  input.setAttribute('aria-controls',list.id);
  list.setAttribute('role','listbox');
  wrap.append(input, list);
  select.after(wrap);
  let index = 0;
  const close = () => {
    list.hidden = true;
    input.setAttribute('aria-expanded','false');
    input.removeAttribute('aria-activedescendant');
  };
  const sync = () => {
    input.value = select.value ? select.selectedOptions[0].text : '';
    input.setCustomValidity('');
    close();
  };
  select.addEventListener('change', sync);
  sync();
  function choose(option) {
    select.value = option.value;
    select.dispatchEvent(new Event('change'));
    input.blur();
  }
  function mark() {
    [...list.children].forEach((el,i) => el.classList.toggle('marked',i===index));
    const active = list.children[index];
    if (active) {
      input.setAttribute('aria-activedescendant',active.id);
      active.scrollIntoView({block:'nearest'});
    }
  }
  function show(query) {
    const words = query.toLowerCase().trim().split(/\s+/);
    const matches = [...select.options].filter(o => (o.value || !input.required) &&
      words.every(w => o.text.toLowerCase().includes(w))).slice(0,50);
    list.replaceChildren();
    matches.forEach((o,i) => {
      const row = document.createElement('div');
      row.id = list.id + i;
      row.setAttribute('role','option');
      row.textContent = o.text;
      row.addEventListener('mousedown',e => e.preventDefault());
      row.addEventListener('click',() => choose(o));
      list.append(row);
    });
    if (!matches.length) list.textContent = 'Совпадений нет';
    index = 0;
    list.hidden = false;
    input.setAttribute('aria-expanded','true');
    mark();
  }
  input.addEventListener('focus', () => { input.select(); show(select.value ? '' : input.value); });
  input.addEventListener('input', () => {
    select.value = '';
    input.setCustomValidity(input.value ? 'Выберите вариант из списка' : '');
    show(input.value);
  });
  input.addEventListener('blur',close);
  input.addEventListener('keydown', event => {
    if (event.key === 'Escape') close();
    if (list.hidden || !list.children.length) return;
    if (event.key === 'Enter') { event.preventDefault(); list.children[index].click(); }
    if (['ArrowDown','ArrowUp'].includes(event.key)) {
      event.preventDefault();
      index = Math.max(0,Math.min(list.children.length-1,index+(event.key==='ArrowDown'?1:-1)));
      mark();
    }
  });
}
document.querySelectorAll('select[data-source]').forEach(select => {
  if (select.options.length > 10 || ['cars','clients','models','work','parts'].includes(select.dataset.source)) searchable(select);
});
const car = document.querySelector('[name="ИДАвтомобиля"]');
car?.addEventListener('change', () => {
  const owner = car.selectedOptions[0]?.dataset.owner;
  for (const name of ['ИДЗаказчика','ИДПлательщика']) {
    const field = document.querySelector('[name="'+name+'"]');
    if (owner && (!field.value || field.value === field.dataset.auto)) {
      field.value = field.dataset.auto = owner;
      field.dispatchEvent(new Event('change'));
    }
  }
});
