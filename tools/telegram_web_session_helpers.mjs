// Local helpers for reviewed Telegram Web UI actions, called only through cua_repl.
// Decisions about relevance, provenance and visual review remain with the operator.
import * as fs from 'node:fs/promises';

export async function createSession(tab, output, root, run) {
  const read = async name => JSON.parse(await fs.readFile(root + name, 'utf8'));
  const write = async (name, data) => fs.writeFile(root + name, JSON.stringify(data, null, 2));
  const registry = await read('web-selected-media.json');
  const selected = new Set(registry.selected_downloads.map(x => `${x.message_id}:${x.field}`));
  const baselineName = `web-run-baseline-${run}.json`;
  try { await fs.access(root + baselineName); }
  catch { await write(baselineName, { keys: [...selected], count: selected.size, recorded_at_utc: new Date().toISOString() }); }

  async function observe() {
    const messages = await tab.playwright.locator('#MiddleColumn .Message[data-message-id]').evaluateAll(es => es.map(e => ({
      message_id: Number(e.getAttribute('data-message-id')), text: e.innerText,
      date_label: e.closest('.message-date-group')?.querySelector('.sticky-date')?.textContent,
      file_name: e.querySelector('.file-title')?.textContent,
      display_size: e.querySelector('.file-subtitle')?.textContent,
    })));
    const evidence = await read('web-message-observations.json');
    const byId = new Map(evidence.messages.map(x => [x.message_id, x]));
    for (const item of messages) if (item.text) byId.set(item.message_id, { ...byId.get(item.message_id), ...item });
    evidence.messages = [...byId.values()];
    evidence.observed_at_utc = new Date().toISOString();
    await write('web-message-observations.json', evidence);
    return messages;
  }

  async function save(id, review) {
    if (!review) throw Error('Explicit original-context review required');
    const pending = await read('web-pending-downloads.json');
    if (selected.has(`${id}:file`) || pending.downloads.some(x => x.id === id)) throw Error(`Already saved: ${id}`);
    const item = await tab.playwright.locator(`#message-${id} .File.interactive`).evaluate(e => ({
      filename: e.querySelector('.file-title')?.textContent,
      display_size: e.querySelector('.file-subtitle')?.textContent,
    }));
    await tab.playwright.locator(`#message-${id} .file-title`).click({ button: 'right' });
    await tab.getAXState({ emit: false });
    await tab.playwright.getByRole('menuitem', { name: 'Download', exact: true })
      .waitFor({ state: 'visible', timeoutMs: 2000 }).catch(() => {});
    if (!await tab.playwright.getByRole('menuitem', { name: 'Download', exact: true }).count()) {
      throw Error(`Download menu absent for ${id}; inspect current UI before retry`);
    }
    const waiting = tab.playwright.waitForEvent('download', { timeoutMs: 30000 }).catch(e => ({ error: String(e) }));
    await tab.playwright.getByRole('menuitem', { name: 'Download', exact: true }).click();
    await tab.getAXState({ emit: false });
    const download = await waiting;
    if (download.error) { output({ id, ...download }); return; }
    const path = await download.path({ timeoutMs: 20000 });
    pending.downloads.push({ id, field: 'file', path, ...item, review });
    await write('web-pending-downloads.json', pending);
    output({ id, path });
  }

  async function photo(id, label, review) {
    if (!review) throw Error('Explicit native visual review required');
    const pending = await read('web-pending-photos.json');
    if (selected.has(`${id}:photo`) || pending.downloads.some(x => x.id === id)) throw Error(`Already saved: ${id}`);
    const path = await tab.playwright.locator(`#message-${id} .media-inner.interactive img.full-media`).downloadMedia({ timeoutMs: 20000 });
    pending.downloads.push({ id, field: 'photo', path, label, review });
    await write('web-pending-photos.json', pending);
    output({ id, path });
  }

  async function query(queryText) {
    const middle = tab.playwright.locator('#MiddleColumn');
    const search = tab.playwright.locator('#MiddleSearch');
    if (await middle.getByRole('button', { name: '900 Pengajian Am STPM', exact: true }).isVisible()) {
      await middle.getByRole('button', { name: 'More options', exact: true }).click();
      await tab.getAXState({ emit: false });
      if (await tab.playwright.getByRole('menuitem', { name: 'Search', exact: true }).count()) {
        await tab.playwright.getByRole('menuitem', { name: 'Search', exact: true }).click();
        await tab.getAXState({ emit: false });
      }
    }
    await search.getByRole('textbox').fill(queryText);
    await tab.getAXState({ emit: false });
    try { await search.locator('.MiddleSearchResult').first().waitFor({ state: 'attached', timeoutMs: 10000 }); }
    catch { output(await search.innerText({})); return []; }
    if ((await search.innerText({})).includes('Show as List')) {
      await search.getByText('Show as List', { exact: true }).click();
      await tab.getAXState({ emit: false });
    }
    return search.locator('.MiddleSearchResult').allTextContents({});
  }
  return { observe, save, photo, query, read, write };
}
