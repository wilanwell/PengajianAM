// Native Telegram Web gallery operations. Relevance and visual review are operator decisions.
export function gallerySession(tab, session, output, options = {}) {
  async function viewerFilename() {
    return tab.playwright.locator('#MediaViewer a[download]').getAttribute('download', {});
  }
  async function recordViewedFilename(id) {
    // Record only rendered UI attributes after the operator's screenshot has been emitted.
    await tab.getAXState({emit:false});
    const filename=await viewerFilename();
    if(!filename)throw Error('Native viewer download filename absent '+id);
    let records;
    try { records=await session.read('web-native-photo-filename-observations.json'); }
    catch { records={items:{}}; }
    records.items[String(id)]={filename,observed_at_utc:new Date().toISOString(),basis:'Native full-view screenshot and rendered Download attribute; no hidden application state'};
    await session.write('web-native-photo-filename-observations.json',records);
    return filename;
  }
  async function ensureItem(id) {
    if(!await tab.playwright.locator('#RightColumn .Profile.custom-scroll').isVisible()) {
      await tab.playwright.locator('#MiddleColumn').getByRole('button',{name:'900 Pengajian Am STPM',exact:true}).click();
      await tab.getAXState({emit:false});
    }
    await tab.playwright.locator('#RightColumn .TabList > div').filter({hasText:/^Media$/}).click();
    await tab.getAXState({emit:false});
    // Native keyboard scrolling only; each page must visibly add gallery items.
    for(let page=0;page<30;page++) {
      if(await tab.playwright.locator('#shared-mediamessage-'+id).count()) return;
      const ids=await tab.playwright.locator('#RightColumn .Media.scroll-item').evaluateAll(es=>es.map(e=>Number(e.id.replace('shared-mediamessage-',''))));
      const before=ids.join('|');
      const key=id>Math.max(...ids)?'Home':'End';
      await tab.playwright.locator('#RightColumn .Profile.custom-scroll').press(key);
      await tab.getAXState({emit:false});
      if(await tab.playwright.locator('#shared-mediamessage-'+id).count())return;
      const after=await tab.playwright.locator('#RightColumn .Media.scroll-item').evaluateAll(es=>es.map(e=>Number(e.id.replace('shared-mediamessage-',''))).join('|'));
      if(after===before)throw Error('Gallery IDs did not change; inspect current native UI for '+id);
    }
    throw Error('Gallery page bound reached; inspect UI');
  }
  async function inspect(ids, filename) {
    const out=[];
    for (const id of ids) {
      await ensureItem(id);
      await tab.playwright.locator('#shared-mediamessage-'+id).click();
      await tab.getAXState({emit:false});
      await tab.getScreenshot();
      const native_download_filename=await recordViewedFilename(id);
      const head=await tab.playwright.locator('#MediaViewer .SenderInfo').innerText({});
      await tab.playwright.locator('#MediaViewer .date').click();
      await tab.getAXState({emit:false});
      await tab.playwright.locator('#message-'+id).waitFor({state:'attached',timeoutMs:1000}).catch(()=>{});
      await tab.getAXState({emit:false});
      const context=await session.observe();
      out.push({id,viewer_header:head,native_download_filename,context});
      // Persist each inspected item even if a later operation is interrupted.
      await session.write(filename,out);
    }
    output(out.map(x=>({...x,context:x.context.filter(o=>Math.abs(o.message_id-x.id)<3)})));
  }
  async function saveOpen(id,label,review) {
    if(!review)throw Error('Explicit native visual review required');
    const registry=await session.read('web-selected-media.json');
    const pending=await session.read('web-pending-photos.json');
    if(registry.selected_downloads.some(x=>x.message_id===id&&x.field==='photo')||pending.downloads.some(x=>x.id===id))throw Error('Already saved '+id);
    const viewed=await session.read('web-native-photo-filename-observations.json');
    const expected=viewed.items[String(id)]?.filename;
    if(!expected)throw Error('Reinspect native full visual to establish download identity before saving '+id);
    await tab.playwright.locator('#MediaViewer').getByRole('button',{name:'Open menu',exact:true}).click();
    await tab.getAXState({emit:false});
    await tab.playwright.locator('#MediaViewer a[download='+JSON.stringify(expected)+']').waitFor({state:'visible',timeoutMs:10000});
    const identity=await tab.playwright.locator('#MediaViewer').evaluate(e=>({
      filename:e.querySelector('a[download]')?.getAttribute('download'),
      downloadSrc:e.querySelector('a[download]')?.getAttribute('href'),
      activeSrc:e.querySelector('.MediaViewerSlide--active img')?.getAttribute('src'),
    }));
    if(identity.filename!==expected||!identity.activeSrc||identity.downloadSrc!==identity.activeSrc)throw Error('Native viewer/Download identity mismatch '+id+'; inspect before retry');
    const reused = options.reusePhoto ? await options.reusePhoto(expected, registry.selected_downloads) : null;
    if(reused) {
      pending.downloads.push({id,field:'photo',path:reused.path,label,review:review+' Existing identical native-filename copy reused after local SHA verification; source message '+reused.message_id+'.',native_download_filename:expected,viewer_download_identity_verified:true});
      await session.write('web-pending-photos.json',pending);
      // Reuse does not click Download, so dismiss its open menu before continuing.
      await tab.playwright.locator('#MediaViewer').getByRole('button',{name:'Open menu',exact:true}).click();
      await tab.getAXState({emit:false});
      output({id,path:reused.path,reused_from_message_id:reused.message_id});
      return;
    }
    const path=await tab.playwright.locator('#MediaViewer a[download='+JSON.stringify(expected)+']').downloadMedia({timeoutMs:30000});
    await tab.getAXState({emit:false});
    // Direct save does not activate Telegram's menu handler. Dismiss menu before Close.
    await tab.playwright.locator('#MediaViewer').getByRole('button',{name:'Open menu',exact:true}).click();
    await tab.getAXState({emit:false});
    pending.downloads.push({id,field:'photo',path,label,review,native_download_filename:expected,viewer_download_identity_verified:true});
    await session.write('web-pending-photos.json',pending);
    output({id,path});
  }
  async function saveReviewed(items) {
    for(const [id,label,review] of items) {
      await ensureItem(id);
      await tab.playwright.locator('#shared-mediamessage-'+id).click();
      await tab.getAXState({emit:false});
      await saveOpen(id,label,review);
      await tab.playwright.getByRole('button',{name:'Close',exact:true}).click();
      await tab.getAXState({emit:false});
      await tab.playwright.locator('#MediaViewer').waitFor({state:'detached',timeoutMs:3000});
    }
  }
  async function reachOriginal(id) {
    // Native chat virtualization can remove a reviewed target; page only through visible chat UI.
    for(let page=0;page<20;page++) {
      if(await tab.playwright.locator('#album-media-message-'+id).count() || await tab.playwright.locator('#message-'+id+' .media-inner.interactive').count())break;
      const visibleIds=await tab.playwright.locator('#MiddleColumn .Message[data-message-id]').evaluateAll(es=>es.map(e=>Number(e.getAttribute('data-message-id'))));
      if(!visibleIds.length || (id>=Math.min(...visibleIds)&&id<=Math.max(...visibleIds)))break;
      const before=visibleIds.join('|');
      await tab.playwright.locator('#MiddleColumn .MessageList.custom-scroll').press(id<Math.min(...visibleIds)?'Home':'End');
      await tab.getAXState({emit:false});
      const after=await tab.playwright.locator('#MiddleColumn .Message[data-message-id]').evaluateAll(es=>es.map(e=>Number(e.getAttribute('data-message-id'))).join('|'));
      if(after===before)break;
    }
  }
  async function openOriginal(id) {
    await reachOriginal(id);
    const album=tab.playwright.locator('#album-media-message-'+id);
    const wasAlbum=!!await album.count();
    const target=wasAlbum?album:tab.playwright.locator('#message-'+id+' .media-inner.interactive');
    if(await target.count()!==1)throw Error('Original photo target missing/ambiguous '+id);
    const loadedImage=target.locator('img.full-media');
    if(await loadedImage.count()===1 && await loadedImage.isVisible()) await loadedImage.click();
    else await target.click();
    await tab.getAXState({emit:false});
    const viewerOpened=await tab.playwright.locator('#MediaViewer').getByRole('button',{name:'Open menu',exact:true}).waitFor({state:'visible',timeoutMs:2000}).then(()=>true,()=>false);
    if(!viewerOpened) {
      // A first click can load the native image without opening its viewer.
      await target.locator('img.full-media').waitFor({state:'visible',timeoutMs:15000}).catch(()=>{});
      await tab.getAXState({emit:false});
      const loaded=await target.evaluate(e=>{const i=e.querySelector('img.full-media');return !!i&&i.complete&&i.naturalWidth>0&&!e.querySelector('.icon-download');});
      if(!loaded)throw Error('Native image is still loading; inspect current UI for '+id);
      await target.locator('img.full-media').click();
      await tab.getAXState({emit:false});
      await tab.playwright.locator('#MediaViewer').getByRole('button',{name:'Open menu',exact:true}).waitFor({state:'visible',timeoutMs:3000});
    }
    // Lazy album materialization can replace a standalone target with several children.
    // Re-open the now-exact child instead of associating the parent's preview with id.
    if(!wasAlbum && await album.count()) {
      await tab.playwright.getByRole('button',{name:'Close',exact:true}).click();
      await tab.getAXState({emit:false});
      await tab.playwright.locator('#MediaViewer').waitFor({state:'detached',timeoutMs:3000});
      await album.click();
      await tab.getAXState({emit:false});
      if(!await tab.playwright.getByRole('button',{name:'Close',exact:true}).count())throw Error('Materialized album viewer did not open '+id);
    }
  }
  async function inspectOriginal(ids,filename) {
    if(ids.length)await reachOriginal(ids[0]);
    const context=await session.observe();
    const albums=await tab.playwright.locator('#MiddleColumn .Message[data-message-id]').evaluateAll(es=>es.filter(e=>e.querySelector('[id^="album-media-message-"]')).map(e=>({
      parent:Number(e.getAttribute('data-message-id')),
      children:[...e.querySelectorAll('[id^="album-media-message-"]')].map(x=>Number(x.id.replace('album-media-message-',''))),
    })));
    const evidence=await session.read('web-message-observations.json');
    const out=[];
    for(const id of ids) {
      const album=albums.find(x=>x.children.includes(id));
      const parent=album?.parent??id;
      const original=context.find(x=>x.message_id===parent);
      if(!original)throw Error('Original context absent '+id);
      if(!evidence.messages.some(x=>x.message_id===id))evidence.messages.push({
        message_id:id,text:'',date_label:original.date_label,
        observation_kind:'native_album_child',shared_context_message_id:parent,
        shared_context_inherited:true,individual_caption_not_exposed:true,native_album_children:album.children,
      });
      await session.write('web-message-observations.json',evidence);
      try { await openOriginal(id); }
      catch(error) { output({id,error:String(error),inspected:out.map(x=>x.id)}); if(String(error).includes("Native image is still loading")) continue; return; }
      await tab.getScreenshot();
      const native_download_filename=await recordViewedFilename(id);
      out.push({id,shared_context_message_id:parent,native_download_filename,context:context.filter(x=>Math.abs(x.message_id-parent)<3)});
      await tab.playwright.getByRole('button',{name:'Close',exact:true}).click();
      await tab.getAXState({emit:false});
      await tab.playwright.locator('#MediaViewer').waitFor({state:'detached',timeoutMs:3000});
      await session.write(filename,out);
    }
    output(out);
  }
  async function saveOriginal(items) {
    for(const [id,label,review]of items) {
      await openOriginal(id);
      await saveOpen(id,label,review);
      await tab.playwright.getByRole('button',{name:'Close',exact:true}).click();
      await tab.getAXState({emit:false});
      await tab.playwright.locator('#MediaViewer').waitFor({state:'detached',timeoutMs:3000});
    }
  }
  async function inspectOriginalOpen(id, filename) {
    await reachOriginal(id);
    await openOriginal(id);
    await tab.getScreenshot();
    const native_download_filename=await recordViewedFilename(id);
    const context=await session.observe();
    const parents=await tab.playwright.locator('#MiddleColumn .Message[data-message-id]').evaluateAll(es=>es.filter(e=>e.querySelector('[id^="album-media-message-"]')).map(e=>({parent:Number(e.getAttribute('data-message-id')),children:[...e.querySelectorAll('[id^="album-media-message-"]')].map(x=>Number(x.id.replace('album-media-message-','')))})));
    const album=parents.find(x=>x.children.includes(id));
    const parent=album?.parent??id;
    if(!context.some(x=>x.message_id===parent))throw Error('Original context absent '+id);
    if(album) {
      const evidence=await session.read('web-message-observations.json');
      if(!evidence.messages.some(x=>x.message_id===id))evidence.messages.push({message_id:id,text:'',date_label:context.find(x=>x.message_id===parent).date_label,observation_kind:'native_album_child',shared_context_message_id:parent,shared_context_inherited:true,individual_caption_not_exposed:true,native_album_children:album.children});
      await session.write('web-message-observations.json',evidence);
    }
    const out={id,shared_context_message_id:parent,native_download_filename,context:context.filter(x=>Math.abs(x.message_id-parent)<3)};
    await session.write(filename,out);
    output(out);
  }
  return {inspect,saveOpen,saveReviewed,inspectOriginal,saveOriginal,inspectOriginalOpen};
}
