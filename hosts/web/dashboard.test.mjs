// This probe is only appended to the loopback benchmark, never the offline page.
const frame = () => new Promise(resolve => requestAnimationFrame(resolve));
const percentile = (a,p) => [...a].sort((x,y) => x-y)[Math.ceil(a.length*p)-1];
function check(ok, message) {
  if (!ok) throw new Error(count + ' rows: ' + message);
}
function at(selector,x,y) {
  const box = $(selector).getBoundingClientRect();
  check(Math.abs(box.x-x)<1 && Math.abs(box.y-y)<1, selector+' at '+box.x+','+box.y);
}
function size(w,h) {
  app.style.width = w+'px';
  app.style.height = h+'px';
}
function type(value) {
  search.value = value;
  search.dispatchEvent(new InputEvent('input',{bubbles:true,data:value}));
}
function measure(operation) {
  const before = performance.now();
  operation();
  void main.scrollHeight;
  return performance.now()-before;
}

// Check the first fully visible row with a real hit test, even when Chrome
// skips layout of distant blocks. Only sample inside the scroll viewport.
function checkRow(index) {
  const y = 596 + index*52 - main.scrollTop + 26;
  const hit = document.elementFromPoint(302,y)?.closest('.order');
  check(hit?.dataset.id === String(index), 'missing order at index '+index);
}

async function resize(samples) {
  let narrow;
  for (let i=0;i<=60;i++) {
    await frame();
    samples.push(measure(() => size(Math.round(640+560*i/60),Math.round(480+320*i/60))));
    if (!i) narrow = main.scrollHeight;
    check(main.scrollWidth <= main.clientWidth, 'horizontal overflow at '+app.clientWidth);
  }
  const wide = main.scrollHeight;
  size(1280,800);
  await frame();
  return narrow > wide;
}

async function runDashboard() {
  const raw = {sort:[],sortDispatch:[],filter:[],compare:[],menu:[],search:[],type:[],scroll:[],
    resize:[],resizeMessages:[],ticks:[],frames:[]};
  const report = {n:count,layout:deferred?"auto":"full",engine:navigator.userAgent,dpr:devicePixelRatio,raw};
  size(1280,800);
  await frame();
  report.mount = measure(start);
  await frame();
  at('nav button',12,80);
  at('#search',676,14);
  at('#live',976,21);
  at('#export',1100,14);
  at('#plot',284,288);
  at('#compare',1196,415);
  at('.table',264,552);
  at('.order',264,596);
  at('#sort',1112,552);
  const rows = $('#rows'), orders = () => rows.querySelectorAll('.order'), first = orders()[0];
  check(!deferred || CSS.supports('content-visibility','auto'),'browser lacks content visibility');
  check(orders().length === count && rows.offsetHeight === count*52,'real orders');
  check(first.querySelectorAll('*').length === 10,'order structure');
  check(first.nextElementSibling.querySelector('.pill').textContent === 'Refunded','initial status');
  report.nodes = app.querySelectorAll('*').length;
  $('.segments button:last-child').click();
  check($('.slot i').offsetHeight === 194,'monthly series');
  $('#reset').click();
  for (let i=0;i<3;i++) {
    await frame();
    raw.compare.push(measure(() => $('#compare').click()));
    check($('#plot').querySelectorAll('i').length === 48 && $('.prior').offsetHeight === 126,'chart series');
    $('#compare').click();
    raw.menu.push(measure(() => trigger.click()));
    check(!menu.hidden,'menu open');
    at('#menu',1100,54);
    menu.firstElementChild.click();
    check(menu.hidden,'menu did not close');
    await frame();
    const refunded = $('#checks label:last-child input');
    const keep = orders()[2];
    raw.filter.push(measure(() => refunded.click()));
    check(orders().length === count-Math.floor((count+2)/4) && orders()[1] === keep,'filter reuse');
    refunded.click();
    await frame();
    const cheapest = orders()[0];
    const startSort = performance.now();
    $('#sort').click();
    raw.sortDispatch.push(performance.now()-startSort);
    void main.scrollHeight;
    void rows.querySelector('.order').offsetHeight;
    raw.sort.push(performance.now()-startSort);
    check(orders()[count-1] === cheapest && orders().length === count,'sort lost nodes');
    let prior = Infinity;
    for (const row of orders()) {
      const cents = (Number(row.dataset.id)*7919)%500000+1000;
      check(cents < prior && row.lastElementChild.textContent === money.format(cents/100),'amount order');
      prior = cents;
    }
    await frame();
    check(document.elementFromPoint(302,622)?.closest('.order') === orders()[0],'sorted first row not hittable');
    $('#sort').click();
    await frame();
    search.focus();
    raw.search.push(measure(() => type('q')));
    check(!orders().length && document.activeElement === search,'search still matches');
    type('');
    check(orders().length === count,'search clear');
  }
  let last = await frame();
  const limit = main.scrollHeight - main.clientHeight;
  for (let i=1;i<=60;i++) {
    main.scrollTop = limit - Math.abs(limit - (i*117) % (2*limit));
    const now = await frame();
    raw.scroll.push(now-last);
    last = now;
    if (i % 10 === 0) checkRow(Math.max(0,Math.ceil((main.scrollTop-532)/52)));
  }
  main.scrollTop = Math.floor(limit/2);
  await frame();
  checkRow(Math.max(0, Math.ceil((main.scrollTop-532)/52)));
  main.scrollTop = main.scrollHeight;
  await frame();
  checkRow(count-1);
  check(Math.abs(orders()[count-1].getBoundingClientRect().bottom-main.getBoundingClientRect().bottom+24)<1,'end unreachable');
  main.scrollTop = 0;
  await frame();
  checkRow(0);
  await resize(raw.resize);
  check(orders().length === count,'resize lost orders');

  const stable = orders()[0];
  const values = () => [...document.querySelectorAll('.metric strong')].map(el=>el.textContent);
  const initial = values();
  let prior = initial;
  const unsubscribe = core.subscribeSlice('metrics', data => {
    if (!core.getViewModel().live) return;
    raw.ticks.push(performance.now());
    const visible = values();
    check(visible.length === 4 && visible.every((v,i) => v === data[i] && v !== prior[i]),'stale metric');
    prior = visible;
  });
  last = await frame();
  live.click();
  at('#spinner',1040,20);
  const spin = $('#spinner').getAnimations()[0];
  check(spin && spin.effect.getTiming().duration === 1000,'spinner stopped');
  while (raw.ticks.length < 20) {
    const now = await frame();
    raw.frames.push(now-last);
    last = now;
    check(raw.frames.length < 2000, 'missing live tick');
  }
  check(spin.currentTime > 0 && orders()[0] === stable,'live replaced table or stalled spinner');
  live.click();
  unsubscribe();
  check(!$('#spinner').getAnimations().length && values().join() === initial.join(),'live did not stop');
  const stopped = core.getRev();
  await new Promise(resolve=>setTimeout(resolve,150));
  check(core.getRev() === stopped,'timer leaked');
  report.ticks = raw.ticks.length;
  report.liveHz = (report.ticks-1)*1000/(raw.ticks.at(-1)-raw.ticks[0]);

  report.messages = measure(() => nav.children[6].click());
  check(!rows.isConnected && main.childElementCount === count && $('.message time').textContent === '08:00','message page');
  const card = main.firstElementChild;
  search.focus();
  for (let i=0;i<3;i++) {
    await frame();
    raw.type.push(measure(() => type('q')));
    check(card === main.firstElementChild && main.childElementCount === count,'typing rebuilt feed');
    type('');
  }
  check(await resize(raw.resizeMessages),'feed did not rewrap');
  report.overview = measure(() => nav.children[0].click());
  check(!card.isConnected && document.querySelectorAll('.order').length === count,'orders page');
  nav.children[1].click();
  check($('.empty') && !$('#rows'),'empty navigation');
  nav.children[0].click();
  size(360,800);
  check(main.scrollWidth <= main.clientWidth && $('.metrics').offsetHeight > 112 && document.querySelectorAll('.order').length === count,'phone layout');
  const debug = window.__denguiDebug;
  const page = debug({cmd:'slice_page',key:'catalog',offset:count-2,limit:10});
  check(page.ok && page.total === count && page.items.length === 2 && page.next_offset === null,'catalog pagination');
  const before = debug({cmd:'slice_page',key:'rows',limit:2,if_rev:page.rev});
  check(before.ok && before.items.join() === '0,1' && before.next_offset === 2,'visible row IDs');
  debug({cmd:'trace_start'});
  $('#sort').click();
  check(!debug({cmd:'slice_page',key:'rows',if_rev:page.rev}).ok,'stale page accepted');
  const top = debug({cmd:'slice_page',key:'rows',limit:1});
  check(top.items[0] === Number($('.order').dataset.id),'agent order disagrees with DOM');
  debug({cmd:'trace_stop'});
  const replay = debug({cmd:'trace_replay'});
  check(replay.verified && replay.compared_final_state && replay.replayed === 1,'sort trace replay');
  for (const key of ['compare','menu','filter','sort','search','type']) report[key] = percentile(raw[key],.5);
  for (const key of ['resize','resizeMessages','scroll','frames']) report[key+'P95'] = percentile(raw[key],.95);
  return {...report,ok:true};
}

let failure;
window.addEventListener('error', e => { failure = e.message; });
runDashboard().then(result => failure ? {ok:false,error:failure} : result)
  .catch(e=>({ok:false,error:failure || String(e)}))
  .then(result=>fetch('/result',{method:'POST',body:JSON.stringify(result)}));
