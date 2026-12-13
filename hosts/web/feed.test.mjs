// Appended only to the loopback browser test, never to the shipped page.
let active;
function timedRows(...args) {
  const start = performance.now();
  const result = bundle.deng_rows(...args);
  if (active) {
    active.pages += performance.now()-start;
    active.units += result.length;
    active.requested += args[2];
  }
  return result;
}
function timedDispatch(event) {
  const start = performance.now();
  const raw = bundle.deng_dispatch(event);
  if (active) {
    active.wire = performance.now() - start;
    active.units = raw.length;
    active.ready = performance.now();
  }
  return raw;
}
function markHost() {
  if (active) {
    active.transfer = performance.now() - active.ready;
    active.received = performance.now();
  }
}
function markMounted() {
  if (active) active.mounted = performance.now();
}
const frame = () => new Promise(resolve => requestAnimationFrame(resolve));
const median = a => [...a].sort((a,b) => a-b)[Math.floor(a.length/2)];
function check(ok, message) {
  if (!ok) throw new Error(count + ' rows: ' + message);
}

function inspectViewport() {
  const cards = [...main.querySelectorAll('.message')];
  const rect = main.getBoundingClientRect();
  const inset = parseFloat(getComputedStyle(main).paddingTop);
  const top = rect.top + inset, bottom = rect.bottom - inset;
  check(cards.length > 0 && cards.length <= 20,'mount bound '+cards.length);
  check(main.scrollWidth <= main.clientWidth,'feed overflow');
  let previous = null, first;
  for (const el of cards) {
    const box = el.getBoundingClientRect(), i = Number(el.getAttribute('aria-posinset'))-1;
    check(el.getAttribute('aria-setsize') === String(count),'accessible set size');
    check(el.querySelector('time').textContent === String(8+Math.floor(i/6)%10).padStart(2,'0')+':'+String(i*7%60).padStart(2,'0'),'wrong card for index '+i);
    if (previous) check(previous.i+1 === i && Math.abs(previous.box.bottom+12-box.top) < 1,'discontinuous rows');
    else check(box.top <= top+1,'leading gap');
    if (!first && box.bottom > top) first = {i,y:box.top-top,el};
    if (box.top >= top && box.bottom <= bottom) {
      check(document.elementFromPoint(box.left+32,box.top+24)?.closest('.message') === el,'card not hittable '+i);
    }
    previous = {box,i,el};
  }
  check(first && previous.box.bottom >= bottom-1,'trailing gap');
  check(paint.range().end - paint.range().start === cards.length,'range disagrees with DOM');
  return {first,last:previous,bottom,mounted:cards.length};
}

async function exerciseList(summary) {
  let highWater = 0;
  const inspect = () => {
    const sample = inspectViewport();
    highWater = Math.max(highWater,sample.mounted);
    return sample;
  };
  const revision = core.getRev();
  const initial = inspect();
  check(initial.first.i === 0,'did not start at zero');
  const seek = paint.scrollToRow;
  for (const invalid of [-1,0.5,count]) {
    let rejected = false;
    try { seek(invalid); } catch (e) { rejected = e instanceof RangeError; }
    check(rejected,'accepted invalid row');
  }
  const target = Math.floor(count/3);
  position.value = target+1;
  $('#jump button').click();
  await frame();
  const found = inspect().first;
  check(found.i === target && Math.abs(found.y)<=1 && found.el === document.activeElement,
    'jump to message '+target+' reached '+found.i+' at '+found.y);
  if (count === 1_000_000) {
    const jumps = [];
    let worst = 0;
    for (let k = 1; k <= 60; k++) {
      const row = (k * 79139) % (count-20);
      const t = performance.now();
      const card = seek(row);
      void card.offsetHeight;
      jumps.push(performance.now()-t);
      await frame();
      const here = inspect().first;
      check(here.i === row && here.el === card,'seek lost row '+row);
      check(paint.range().first === row,'incorrect first index '+row);
      worst = Math.max(worst,Math.abs(here.y));
      check(worst <= 1,'jump drifted by '+worst);
    }
    summary.jumpMaxShift = worst;
    summary.jumpP95 = [...jumps].sort((a,b)=>a-b)[56];
    summary.rawJumps = jumps;
  }
  check(seek(count-1) === inspect().last.el,'jump to last message');
  seek(0);
  const intervals = [];
  let stamp = await frame();
  for (let i=0;i<60;i++) {
    const limit = main.scrollHeight - main.clientHeight;
    main.scrollTop = limit - Math.abs(limit - ((i+1)*117) % (2*limit));
    const now = await frame();
    intervals.push(now-stamp);
    stamp = now;
    inspect();
  }
  main.scrollTop = Math.floor((main.scrollHeight-main.clientHeight)/2);
  await frame();
  const mid = inspect().first;
  const above = mid.el.previousElementSibling;
  check(above,'missing prefetched card');
  // Let observations from mounting settle so only this padding edit can
  // trigger the correction. The content box itself stays the same size.
  await frame();
  await frame();
  above.style.paddingBottom = '85px';
  await frame();
  await frame();
  const later = inspect().first;
  check(later.el === mid.el && Math.abs(later.y-mid.y)<=1,
    'measurement shifted anchor '+mid.i+' ('+mid.y+') to '+later.i+' ('+later.y+')');
  if (count === 1_000_000) seek(mid.i);
  else main.scrollTop += mid.y;
  await frame();
  const before = inspect().first;
  let maxShift = 0;
  for (const width of [640,360,320,460,461,690,691,768,769,900,951,1101,1280]) {
    app.style.width = width+'px';
    await frame();
    await frame();
    const here = inspect().first;
    check(here.i === before.i,'resize lost row '+before.i+' to '+here.i);
    const header = $('header');
    check(header.scrollWidth <= header.clientWidth,'header overflow at '+width);
    check(header.getBoundingClientRect().right <= app.getBoundingClientRect().right+1,'header clipped at '+width);
    if (count === 1_000_000 && width === 691) {
      // The navigation rail and heading have just appeared. Allow for
      // wider system fonts even on hosts with narrow default digits.
      header.style.letterSpacing = '0.12em';
      try {
        check(header.scrollWidth <= header.clientWidth,'wide text overflow at '+width);
        const bounds = header.getBoundingClientRect();
        for (const selector of ['h1','#position','#size','#jump button','#live','#export']) {
          const box = $(selector).getBoundingClientRect();
          check(box.width > 0 && box.left >= bounds.left && box.right <= bounds.right,
            selector+' unavailable at '+width);
        }
      } finally {
        header.style.removeProperty('letter-spacing');
      }
    }
    maxShift = Math.max(maxShift, Math.abs(here.y-before.y));
    check(maxShift <= 1,'resize shifted anchor');
  }
  main.scrollTop = main.scrollHeight;
  await frame();
  await frame();
  await frame();
  const tail = inspect().last.el;
  for (const padding of ['16.25px','42.5px']) {
    tail.style.paddingBottom = padding;
    await frame();
    await frame();
    const end = inspect();
    check(Math.abs(end.last.box.bottom-end.bottom)<=1,'fractional bottom lost pin');
  }
  for (const width of [1280,360,1280]) {
    app.style.width = width+'px';
    await frame();
    await frame();
    const end = inspect();
    check(end.last.i === count-1 && Math.abs(end.last.box.bottom-end.bottom)<=1,'bottom not pinned');
  }
  main.scrollTop = 0;
  await frame();
  check(inspect().first.i === 0 && core.getRev() === revision,'scroll changed application revision');
  const page = core.debug({cmd:'slice_page',key:'feed',offset:count-1,limit:2});
  check(page.ok && page.total === count && page.items.length === 1 && page.next_offset === null,'agent last item');
  if (summary.feed === 'paged') {
    const g = page.generation;
    typeSearch('q');
    check(core.readRows('feed',count-1,1,g).items[0][2] === page.items[0][2],'unrelated revision invalidated rows');
    for (const [start,limit] of [[-1,1],[0,101],[1.5,1],[0,0]]) {
      let invalid = false;
      try { core.readRows('feed',start,limit,g); } catch (e) { invalid = e instanceof RangeError; }
      check(invalid,'invalid range accepted');
    }
    const agent = window.__denguiFeed;
    const range = agent.scrollToRow(count-1,g);
    check(range.end === count && inspect().last.el === document.activeElement,'agent seek');
    nav.children[0].click();
    let rejected = false;
    try { core.readRows('feed',0,1,g); } catch { rejected = true; }
    check(rejected,'stale page accepted');
    nav.children[6].click();
    let stale = false;
    try { agent.scrollToRow(count-1,g); } catch { stale = true; }
    check(stale && inspect().first.i === 0,'stale jump accepted');
    nav.children[0].click();
  } else nav.children[0].click();
  await frame();
  check(!initial.first.el.isConnected && !$('.message') && $('#rows'),'list did not detach');
  let closed = false;
  try { seek(0); } catch { closed = true; }
  check(closed,'destroyed list accepted seek');
  summary.highWater = highWater;
  summary.maxShift = maxShift;
  summary.intervalP95 = [...intervals].sort((a,b)=>a-b)[56];
  summary.intervals = intervals;
}

function typeSearch(text) {
  search.value = text;
  search.dispatchEvent(new InputEvent('input',{bubbles:true,data:text}));
}
async function measureFeed() {
  const feed = params.get('feed');
  app.style.width = '1280px';
  app.style.height = '800px';
  start();
  await frame();
  const raw = [];
  for (let i=0;i<5;i++) {
    await frame();
    active = {pages:0,requested:0};
    const t = performance.now();
    nav.children[6].click();
    void main.scrollHeight;
    const end = performance.now();
    const {wire, pages, requested, units, transfer, received, mounted} = active;
    active = null;
    check(Number.isFinite(mounted) && Number.isFinite(received) && units > 0,'missing instrumentation');
    check($('.message time')?.textContent === '08:00','first message');
    const cards = document.querySelectorAll('.message').length;
    raw.push({wire, pages, units, transfer, render:mounted-received, layout:end-mounted, total:end-t, cards, requested});
    check(feed === 'full' ? cards === count : cards <= 18 && cards > 0, 'wrong card count '+cards);
    if (feed === 'paged') check(requested <= 18 && requested >= cards,'unbounded page reads');
    if (i < 4) {
      await frame();
      nav.children[0].click();
    }
  }
  const summary = {ok:true, n:count, feed, raw, engine:navigator.userAgent};
  for (const key of Object.keys(raw[0])) summary[key] = median(raw.map(r => r[key]));
  if (feed !== 'full') await exerciseList(summary);
  return summary;
}
let failure;
window.addEventListener('error', e => { failure = e.message; });
measureFeed().then(report=>failure ? {ok:false,error:failure} : report)
  .catch(e => ({ok:false,error:failure || String(e)}))
  .then(report=>fetch('/result',{method:'POST',body:JSON.stringify(report)}));
