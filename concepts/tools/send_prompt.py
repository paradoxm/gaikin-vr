# usage: python3 send_prompt.py <out.js> <prompt text file>
# -> JS that types the prompt into the Gemini box (replacing any leftover text), waits until the send
#    button is enabled (attachments uploaded) and presses «Отправить сообщение».
import json, sys

prompt = open(sys.argv[2]).read().strip()
open(sys.argv[1], 'w').write("""async () => {
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const ed = document.querySelector('rich-textarea .ql-editor');
  if (!ed) return 'no prompt box';
  ed.focus();
  document.execCommand('selectAll', false);
  document.execCommand('delete', false);
  document.execCommand('insertText', false, %s);
  for (let i = 0; i < 120; i++) {
    await sleep(500);
    const b = [...document.querySelectorAll('button')].find(b => /Отправить/.test(b.getAttribute('aria-label') || ''));
    if (b && !b.disabled && b.getAttribute('aria-disabled') !== 'true') {
      window.__kvfSent = document.querySelectorAll('model-response').length;  // wait_* scripts grab only newer answers
      b.click();
      return 'sent';
    }
  }
  return 'NOT SENT: send button missing or disabled for 60 s (upload stuck?)';
}
""" % json.dumps(prompt))
