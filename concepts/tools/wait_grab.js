async () => {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  for (let i = 0; i < 80; i++) {
    // only the answer to our prompt: send_prompt.js stored how many answers the page had before sending
    const all = [...document.querySelectorAll('model-response')], last = all.length > (window.__kvfSent ?? 0) ? all.pop() : null;
    const im = last && [...last.querySelectorAll('img')].filter(i => i.complete && i.naturalWidth > 300).pop();
    if (im) {
      await sleep(1500);
      const c = document.createElement('canvas');
      c.width = im.naturalWidth; c.height = im.naturalHeight;
      c.getContext('2d').drawImage(im, 0, 0);
      return c.toDataURL('image/png');
    }
    const text = last?.innerText || '';  // a refusal comes as text with no image: stop instead of waiting 4 min
    if (i > 3 && /hard time|error|can.t|cannot|something else|went wrong|try your request again|не могу|не удалось|не получится|ошибк|не для меня|языковая модель|language model/i.test(text)) return 'NO IMAGE: ' + text.slice(0, 300);
    await sleep(3000);
  }
  return 'TIMEOUT ' + (document.querySelector('model-response')?.innerText || '').slice(0, 300);
}
