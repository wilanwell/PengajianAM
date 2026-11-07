// Run from cua_repl with the existing CNM tab. Use only the reviewed PDF queue.
import * as fs from 'node:fs/promises';
import path from 'node:path';

const ids = rows => new Map(rows.map(r => [r.message_id, r]));
const normal = s => s.normalize('NFKC').toLowerCase().replace(/[^\p{L}\p{N}]/gu, '');
const indexOf = line => Number(/^\s*(\d+)/.exec(line)?.[1]);

function filenameMatches(original, local) {
  const base = local.replace(/\.pdf$/i, '');
  const expected = normal(original.replace(/\.pdf$/i, ''));
  return local.toLowerCase().endsWith('.pdf') &&
    [base, base.replace(/\s*\(\d+\)$/, '')].some(name => normal(name) === expected);
}

function sizeMatches(display, bytes) {
  const last = display.split('/').at(-1).trim();
  const match = /^([\d.,]+)\s*(B|KB|MB|GB)$/i.exec(last);
  if (!match) return false;
  const unit = { B: 1, KB: 1024, MB: 1024 ** 2, GB: 1024 ** 3 }[match[2].toUpperCase()];
  const tolerance = match[1].includes('.') ? 0.11 : 0.99;
  return Math.abs(bytes / unit - Number(match[1].replaceAll(',', ''))) <= tolerance + 1 / unit;
}

function block(tree, id) {
  const lines = tree.split('\n');
  const start = lines.findIndex(l => l.endsWith('container message-' + id));
  if (start < 0) return [];
  const indent = lines[start].match(/^\s*/)[0].length;
  const result = [];
  for (let i = start + 1; i < lines.length && lines[i].match(/^\s*/)[0].length > indent; i++) {
    result.push(lines[i]);
  }
  return result;
}

export async function openReview(tab, root, downloads) {
  const read = async name => JSON.parse(await fs.readFile(path.join(root, name), 'utf8'));
  async function write(name, data) {
    const dest = path.join(root, name);
    const temp = dest + '.saving';
    await fs.writeFile(temp, JSON.stringify(data, null, 2));
    await fs.rename(temp, dest);
  }
  const inventory = await read('web-files-observation.json');
  const source = inventory.chat_url;
  const files = ids(inventory.files);
  const evidence = ids((await read('web-message-observations.json')).messages);
  const decisions = ids((await read('web-pdf-screening-decisions.json')).selected_pending_download);
  const ledger = await read('web-pending-downloads.json');
  const active = new Set(ledger.downloads.map(x => x.id));
  const registry = ids((await read('web-selected-media.json')).selected_downloads);
  const status = await read('web-pdf-transfer-status.json');
  const waiting = new Map(status.waiting.filter(x => x.f && !active.has(x.id)).map(x => [x.id, x]));
  const history = new Map(status.retry_history || []);
  const forwardFile = await read('web-verified-forward-origins.json');
  const proofs = new Map(forwardFile.proofs.map(x => [x.from_message_id, x]));
  const names = new Map();
  const listeners = new Set();
  const arrivals = [];
  for (const file of files.values()) names.set(file.filename, (names.get(file.filename) || 0) + 1);
  const pending = () => [...decisions.values()].filter(c => !active.has(c.message_id));
  const ax = () => tab.getAXState({ emit: false, disableDiffing: true });
  const visible = () => tab.playwright.locator('#MiddleColumn').evaluate(e =>
    [...e.querySelectorAll('.Message[data-message-id]')].filter(m => m.querySelector('.file-title'))
      .map(m => Number(m.dataset.messageId)));
  async function assertSource() {
    if (await tab.url() !== source) throw Error('The tab left the authorized source');
    const commentsCoverTab = () => tab.playwright.evaluate(() =>
      document.elementFromPoint(40, 31)?.id === 'codex-browser-sidebar-comments-root');
    if (await commentsCoverTab()) {
      // Exit the transparent host annotation layer through its ordinary UI.
      await tab.pressKey(null, 'Escape');
      await ax();
      if (await commentsCoverTab()) throw Error('Browser comment layer still covers Telegram');
    }
  }
  async function closeMenu() {
    if (await tab.playwright.getByRole('menuitem').count()) {
      await tab.pressKey(null, 'Escape');
      await ax();
    }
  }
  async function searchInFront() {
    const tree = await ax();
    const start = tree.indexOf('container MiddleSearch');
    return start >= 0 && tree.slice(start).includes('text field (settable)');
  }
  async function closeSearch() {
    for (let i = 0; i < 2 && await searchInFront(); i++) {
      await tab.playwright.locator('#MiddleSearch .icon-arrow-left.back-icon').click();
      await ax();
    }
  }
  async function openSearch() {
    if (await searchInFront()) return;
    await tab.playwright.locator('#MiddleColumn').getByRole('button', {name: 'More options', exact: true}).click();
    await ax();
    await tab.playwright.getByRole('menuitem', {name: 'Search', exact: true}).click();
    await ax();
  }
  async function saveStatus() {
    status.checked_at_utc = new Date().toISOString();
    status.remaining_ids = pending().map(x => x.message_id);
    status.waiting = [...waiting.values()];
    status.retry_history = [...history];
    await write('web-pdf-transfer-status.json', status);
  }
  async function add(item) {
    if (active.has(item.id)) return;
    ledger.downloads.push(item);
    try { await write('web-pending-downloads.json', ledger); }
    catch (error) { ledger.downloads.pop(); throw error; }
    active.add(item.id);
    waiting.delete(item.id);
  }
  async function verify(item, file) {
    const name = path.basename(file);
    if (path.dirname(path.resolve(file)) !== path.resolve(downloads) ||
        item.before.includes(name) || !filenameMatches(item.f.filename, name)) return false;
    const stat = await fs.stat(file);
    if (stat.mtimeMs < item.start - 2000 || !sizeMatches(item.f.display_size, stat.size)) return false;
    const bytes = await fs.readFile(file);
    if (!bytes.subarray(0, 5).equals(Buffer.from('%PDF-')) ||
        !bytes.subarray(-8192).includes(Buffer.from('%%EOF'))) return false;
    await add({ id: item.id, field: 'file', path: file, ...item.f, review: item.review });
    return true;
  }
  async function reconcile() {
    for (const {item, file} of arrivals.splice(0)) {
      if (!file || active.has(item.id)) continue;
      const basename = path.basename(file);
      const ambiguous = [...waiting.values()].some(w => w.id !== item.id &&
        !w.before.includes(basename) && filenameMatches(w.f.filename, basename) &&
        w.f.display_size === item.f.display_size);
      if (!ambiguous) await verify(item, file);
    }
    const byTitle = new Map();
    for (const w of waiting.values()) {
      if (active.has(w.id)) continue;
      const key = normal(w.f.filename.replace(/\.pdf$/i, ''));
      if (!byTitle.has(key)) byTitle.set(key, []);
      byTitle.get(key).push(w);
    }
    for (const name of await fs.readdir(downloads)) {
      if (!name.toLowerCase().endsWith('.pdf')) continue;
      const stem = name.slice(0, -4);
      const candidates = new Set([...(byTitle.get(normal(stem)) || []),
        ...(byTitle.get(normal(stem.replace(/\s*\(\d+\)$/, ''))) || [])]);
      const possible = [...candidates].filter(w => !w.before.includes(name));
      if (!possible.length) continue;
      const file = path.join(downloads, name);
      const st = await fs.stat(file);
      const matches = possible.filter(w => sizeMatches(w.f.display_size, st.size) && st.mtimeMs >= w.start - 2000);
      if (matches.length === 1 && !active.has(matches[0].id)) await verify(matches[0], file);
    }
  }
  async function search(record, target) {
    await assertSource();
    await openSearch();
    const date = record.display_size_and_date.split('•').at(-1).replace(/, \d{1,2}:\d\d [AP]M$/, '');
    await tab.playwright.locator('#MiddleSearch input').fill(record.filename.replace(/\.pdf$/i, '').trim());
    let tree = await ax();
    for (let k = 0; k < 3; k++) {
      const lines = tree.split('container MiddleSearch').at(-1).split('\n');
      const hit = lines.find(l => l.includes(' button ') && l.includes('CNM') && l.includes(date));
      if (hit) {
        await tab.click(indexOf(hit));
        await ax();
        return (await visible()).includes(target);
      }
      const unique = lines.some(l => l.trim().endsWith('text 1 of 1'));
      const next = lines.find(l => l.endsWith('button Focus next result'));
      if (unique && next && k > 0) {
        await tab.click(indexOf(next));
        tree = await ax();
        if ((await visible()).includes(target)) return true;
      }
      const list = lines.find(l => l.endsWith('button Show as List'));
      if (list) await tab.click(indexOf(list));
      tree = await ax();
    }
    return false;
  }
  async function reach(id) {
    await assertSource();
    await closeMenu();
    if ((await visible()).includes(id)) {
      const lines = (await ax()).split('container MiddleSearch').at(-1).split('\n');
      const chat = lines.find(l => l.endsWith('button Show as Chat'));
      if (chat) {
        await tab.click(indexOf(chat));
        await ax();
      }
      return (await visible()).includes(id);
    }
    const record = files.get(id);
    if (!record) return false;
    const anchors = [...files.values()].filter(r => r.message_id !== id &&
      Math.abs(r.message_id - id) < 24 && names.get(r.filename) === 1 && r.filename.length < 72)
      .sort((a, b) => Math.abs(a.message_id - id) - Math.abs(b.message_id - id)).slice(0, 2);
    for (const r of names.get(record.filename) > 3 ? [...anchors, record] : [record, ...anchors]) {
      if (await search(r, id).catch(() => false)) return true;
    }
    return false;
  }
  async function submit(c, alreadyMounted = false) {
    const id = c.message_id;
    if (active.has(id) || !decisions.has(id)) return 'already_done';
    await assertSource();
    if (!alreadyMounted && !await reach(id)) return 'not_located';
    const row = tab.playwright.locator('#message-' + id + ' .file-title');
    try {
      if ((await row.textContent({timeoutMs: 2000})) !== c.filename) return 'not_located';
      await row.click({button: 'right', timeoutMs: 3000});
    } catch (error) {
      const title = block(await ax(), id).find(l => l.trim().endsWith('text ' + c.filename));
      if (!title) throw error;
      await tab.click(indexOf(title), {mouseButton: 'right'});
    }
    const download = tab.playwright.getByRole('menuitem', {name:'Download', exact:true});
    const cancel = tab.playwright.getByRole('menuitem', {name:'Cancel Download', exact:true});
    await download.or(cancel).first().waitFor({state:'visible', timeoutMs:2200}).catch(() => {});
    if (await cancel.isVisible()) {
      const current = await tab.playwright.locator('#message-' + id + ' .File.interactive').innerText();
      const previous = history.get(id);
      if (!previous || previous.progress !== current || Date.now() - previous.time < 120000) {
        await tab.pressKey(null, 'Escape');
        await ax();
        return { status: 'observe_transfer', progress: current };
      }
      await cancel.click();
      await ax();
      await tab.playwright.locator('#message-' + id + ' .file-title').click({ button: 'right' });
      await download.waitFor({state:'visible',timeoutMs:2500}).catch(() => {});
    }
    if (!await download.isVisible()) {
      await closeMenu();
      return 'menu_unavailable';
    }
    const observed = evidence.get(id);
    let w = waiting.get(id);
    if (!w) {
      w = { id, review: c.review, f: { filename: c.filename, display_size: observed.display_size },
        start: Date.now(), before: (await fs.readdir(downloads)).filter(n => filenameMatches(c.filename, n)) };
      waiting.set(id, w);
    }
    // Menus share one tab and are operated serially. File transfers can overlap.
    // Bound outstanding listeners and reconcile each path with its actual file.
    if (listeners.size >= 3) await Promise.race(listeners);
    const event = tab.playwright.waitForEvent('download', { timeoutMs: 15000 })
      .then(d => d.path({ timeoutMs: 15000 }))
      .then(file => { if (file) arrivals.push({item: w, file}); })
      .catch(() => {}).finally(() => listeners.delete(event));
    listeners.add(event);
    await download.click();
    await download.waitFor({state:'hidden',timeoutMs:2000}).catch(() => {});
    return 'submitted';
  }
  async function downloadCheckedGroup(expectedIds) {
    await assertSource();
    await reconcile();
    const selected = await tab.playwright.locator('#MiddleColumn').evaluate(e =>
      [...e.querySelectorAll('.Message.is-selected[data-message-id]')].map(m => ({
        id: Number(m.dataset.messageId), filename: m.querySelector('.file-title')?.textContent,
      })));
    const allowed = new Set(expectedIds);
    if (!selected.length || selected.length !== allowed.size || selected.some(r =>
      !allowed.has(r.id) || active.has(r.id) || decisions.get(r.id)?.filename !== r.filename)) {
      throw Error('Native selection differs from reviewed PDF IDs');
    }
    const tree = await ax();
    const countLabel = selected.length === 1 ? '1 message selected' : selected.length + ' messages selected';
    const control = tree.split('\n').find(l => l.trim().endsWith('button Download'));
    if (!control || !tree.includes(countLabel)) throw Error('Native group download not ready');
    const names = await fs.readdir(downloads);
    for (const r of selected) {
      if (!waiting.has(r.id)) {
        waiting.set(r.id, {id: r.id, f: {filename: r.filename, display_size: evidence.get(r.id).display_size},
          review: decisions.get(r.id).review, start: Date.now(),
          before: names.filter(n => filenameMatches(r.filename, n))});
      }
    }
    await saveStatus();
    const event = tab.playwright.waitForEvent('download', {timeoutMs: 16000})
      .then(d => d.path({timeoutMs: 20000})).catch(() => null);
    await tab.click(indexOf(control));
    await ax();
    const firstFile = await event;
    await fs.appendFile(path.join(root, 'web-native-group-downloads.jsonl'), JSON.stringify({
      checked_at_utc: new Date().toISOString(), selected_ids: [...allowed], first_download_path: firstFile,
    }) + '\n');
    await reconcile();
    await saveStatus();
    return {requested: selected.map(r => r.id), verified: selected.filter(r => active.has(r.id)).map(r => r.id),
      firstFile, remaining: pending().length};
  }
  async function selectGroup(items) {
    await assertSource();
    await closeMenu();
    await closeSearch();
    const selected = tab.playwright.locator('#MiddleColumn .Message.is-selected[data-message-id]');
    if (await selected.count()) {
      await tab.pressKey(null, 'Escape');
      await ax();
    }
    const first = items[0];
    const title = tab.playwright.locator('#message-' + first.message_id + ' .file-title');
    if (await title.textContent() !== first.filename) throw Error('Original selection title changed');
    await title.click({button: 'right', timeoutMs: 3000});
    await ax();
    await tab.playwright.getByRole('menuitem', {name: 'Select', exact: true}).click();
    await ax();
    for (const c of items.slice(1)) {
      const checkbox = tab.playwright.locator('#message-' + c.message_id +
        ' .message-select-control:not(.group-select)');
      if (await checkbox.count() !== 1) throw Error('Individual file checkbox unavailable');
      await checkbox.click({timeoutMs: 3000});
    }
    await ax();
    return downloadCheckedGroup(items.map(c => c.message_id));
  }
  async function runGroups(duration) {
    const start = Date.now(), initial = active.size, tried = new Set(), groups = [], errors = [];
    while (Date.now() - start < duration) {
      await reconcile();
      const options = pending().filter(c => !tried.has(c.message_id) &&
        ![...waiting.values()].some(w => w.id !== c.message_id &&
          normal(w.f.filename) === normal(c.filename) && w.f.display_size === evidence.get(c.message_id).display_size));
      if (!options.length) break;
      let mounted = new Set(await visible());
      let available = options.filter(c => mounted.has(c.message_id));
      if (available.length < 2) {
        const candidates = options.map(c => ({c, neighbors: options.filter(n =>
          Math.abs(n.message_id - c.message_id) < 25).length}));
        candidates.sort((a, b) => b.neighbors - a.neighbors ||
          (history.get(a.c.message_id)?.attempts || 0) - (history.get(b.c.message_id)?.attempts || 0));
        const c = candidates[0].c;
        if (!await reach(c.message_id).catch(() => false)) {tried.add(c.message_id); continue;}
        mounted = new Set(await visible());
        available = options.filter(item => mounted.has(item.message_id));
      }
      const titles = new Set(), group = [];
      for (const c of available) {
        const key = normal(c.filename);
        if (titles.has(key)) continue;
        titles.add(key);
        group.push(c);
        if (group.length === 8) break;
      }
      if (!group.length) break;
      group.forEach(c => tried.add(c.message_id));
      try {
        if (group.length === 1) await submit(group[0]);
        else groups.push(await selectGroup(group));
      } catch (error) {
        errors.push(String(error).split('\n')[0]);
        await closeMenu();
        if (await tab.playwright.locator('#MiddleColumn .Message.is-selected[data-message-id]').count()) {
          await tab.pressKey(null, 'Escape');
          await ax();
        }
      }
      await saveStatus();
    }
    await reconcile();
    await saveStatus();
    return {verified: active.size - initial, remaining: pending().length, tried: tried.size,
      groups: groups.map(g => g.requested.length), errors: errors.slice(-3)};
  }
  async function linkProofs() {
    for (const proof of proofs.values()) {
      for (const [id, other] of [[proof.from_message_id, proof.message_id],
                                 [proof.message_id, proof.from_message_id]]) {
        const c = decisions.get(id);
        if (!c || active.has(id) || !registry.has(other)) continue;
        const original = registry.get(other);
        if (original.original_filename !== c.filename || original.display_size !== evidence.get(id)?.display_size) continue;
        await add({ id, field: 'file', filename: c.filename, review: c.review, forward_origin: proof });
      }
    }
  }
  async function traceForward(id) {
    const message = evidence.get(id);
    if (!message?.file_name || !/^Forwarded from\s*(?:🇲🇾\s*)?Pengajian Am 900 STPM @CNM/i.test(message.text)) return null;
    if (!await reach(id)) return null;
    const before = await ax();
    const sender = block(before, id).find(l => /\btext\s+Pengajian Am 900 STPM @CNM/.test(l));
    if (!sender) return null;
    async function matchingInViewport() {
      return tab.playwright.locator('#MiddleColumn').evaluate((e, filename) => {
        const view = e.querySelector('.MessageList.custom-scroll').getBoundingClientRect();
        return [...e.querySelectorAll('.Message[data-message-id]')].flatMap(m => {
          const title = m.querySelector('.file-title');
          if (title?.textContent !== filename) return [];
          const rect = title.getBoundingClientRect();
          if (rect.bottom <= view.top || rect.top >= view.bottom) return [];
          return [{id: Number(m.dataset.messageId), size: m.querySelector('.file-subtitle')?.textContent,
            edited: /\bedited\s+\d/i.test(m.innerText)}];
        });
      }, message.file_name);
    }
    const previous = await matchingInViewport();
    await tab.click(indexOf(sender));
    const after = await ax();
    await assertSource();
    const matches = await matchingInViewport();
    if (matches.length !== 1) return null;
    const origin = matches[0];
    if (origin.id >= id || origin.edited || previous.some(x => x.id === origin.id) ||
        origin.size !== message.display_size ||
        !block(after, origin.id).some(l => l.trim().endsWith('text ' + message.file_name))) return null;
    const proof = {from_message_id:id, message_id:origin.id, chat_url_before:source, chat_url_after:source,
      native_forward_navigation_verified:true, observed_at_utc:new Date().toISOString(),
      basis:'Native CNM forwarded-from link navigated to one visible matching original PDF; matching title and size, no edit label.'};
    proofs.set(id, proof);
    forwardFile.proofs = [...proofs.values()];
    await write('web-verified-forward-origins.json', forwardFile);
    await linkProofs();
    return origin.id;
  }
  async function run(duration, forceIds = [], onlyRequested = false) {
    await reconcile();
    await linkProofs();
    const start = Date.now(), initial = active.size, tried = new Set();
    const priority = [...new Set([...forceIds, ...[...proofs.values()].map(p => p.message_id)])];
    while (Date.now() - start < duration) {
      const mounted = new Set(await visible());
      const mountedIds = [...mounted];
      const center = mountedIds.length ? mountedIds[Math.floor(mountedIds.length / 2)] : 0;
      const eligible = pending().filter(c => !tried.has(c.message_id) &&
        (!onlyRequested || forceIds.includes(c.message_id)) &&
        ![...waiting.values()].some(w => w.id !== c.message_id &&
          normal(w.f.filename) === normal(c.filename) &&
          w.f.display_size === evidence.get(c.message_id)?.display_size));
      const ranked = eligible.sort((a, b) => {
        const rank = c => (mounted.has(c.message_id) ? 0 : 12) +
          (priority.includes(c.message_id) ? 0 : 2) + Math.min(6, history.get(c.message_id)?.attempts || 0);
        return rank(a) - rank(b) || Math.abs(a.message_id - center) - Math.abs(b.message_id - center);
      });
      if (!ranked.length) break;
      const c = ranked[0], id = c.message_id;
      tried.add(id);
      const res = await submit(c, mounted.has(id)).catch(e => String(e));
      if (typeof res === 'string' && (res.startsWith('Error') || res.includes('deadline'))) await closeMenu();
      const previous = history.get(id);
      history.set(id, { status: typeof res === 'string' ? res : res.status, time: Date.now(),
        progress: res.progress ?? previous?.progress, attempts: (previous?.attempts || 0) + 1 });
      if (tried.size % 5 === 0) { await reconcile(); await saveStatus(); }
    }
    await reconcile();
    await saveStatus();
    return { verified: active.size - initial, remaining: pending().length, tried: tried.size };
  }
  return {run, runGroups, reach, submit, downloadCheckedGroup, pending, reconcile, saveStatus, linkProofs,
    traceForward, proofs, evidence, registry, active};
}
