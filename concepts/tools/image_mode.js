async () => {
  // Turn on «Создание изображений» in a fresh Gemini chat (16:9 if the aspect control exists; the prompts also
  // say 16:9, since Gemini sometimes has no aspect button). Gemini may keep the mode from the last chat.
  const ASPECT = window.__kvfAspect || '16:9';  // comics: set window.__kvfAspect = '1:1' first
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const find = (sel, text) => [...document.querySelectorAll(sel)].find(e => (e.getAttribute('aria-label') || e.textContent || '').includes(text));
  const need = (sel, text) => find(sel, text) || (() => { throw new Error('Gemini UI changed, not found: ' + text); })();
  // a plain .click() is sometimes ignored by Gemini's menus; send the whole mouse sequence
  const press = el => { const r = el.getBoundingClientRect(), o = {bubbles: true, cancelable: true, clientX: r.x + r.width / 2, clientY: r.y + r.height / 2, button: 0};
    for (const t of ['pointerdown', 'mousedown', 'pointerup', 'mouseup']) el.dispatchEvent(new (t.startsWith('pointer') ? PointerEvent : MouseEvent)(t, o));
    el.click(); };
  const escape = () => [document.activeElement, document].forEach(t => t?.dispatchEvent(new KeyboardEvent('keydown', {key: 'Escape', bubbles: true})));
  for (let i = 0; i < 20 && !find('button', 'Загрузка и инструменты'); i++) await sleep(500);
  await sleep(1000);
  const vid = find('button', 'Отменить выбор: Видео');
  if (vid) { press(vid); await sleep(800); }
  // after a page load the menu can show the item as checked while the mode is off: the first press only
  // resyncs it, so press until the chip «Отменить выбор: Изображения» appears
  for (let attempt = 0; attempt < 4 && !find('button', 'Отменить выбор: Изображения'); attempt++) {
    if (!find('[role=menuitemcheckbox]', 'Создание изображений')) { press(need('button', 'Загрузка и инструменты')); await sleep(1000); }
    const item = find('[role=menuitemcheckbox]', 'Создание изображений');
    if (item) press(item);
    for (let i = 0; i < 10 && !find('button', 'Отменить выбор: Изображения'); i++) await sleep(300);
  }
  if (!find('button', 'Отменить выбор: Изображения')) return 'image mode not on';
  await sleep(800);
  if (find('button', 'Соотношение сторон') && !find('button', 'Соотношение сторон, ' + ASPECT)) {
    press(find('button', 'Соотношение сторон')); await sleep(800);
    press(need('[role=menuitemradio]', ASPECT)); await sleep(500);
    escape();  // the button label updates only after the menu closes
    for (let i = 0; i < 10 && !find('button', 'Соотношение сторон, ' + ASPECT); i++) await sleep(300);
    if (!find('button', 'Соотношение сторон, ' + ASPECT)) return 'aspect not ' + ASPECT;
  }
  return true;
}
