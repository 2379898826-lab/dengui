import * as bundle from './dashboard.bundle.js';
import { createDengCore } from './deng-core.js';
import { reconcile, bindFixedRows, bindMeasuredRows } from './deng-keyed.js';
import * as measured from './measured.js';

const $ = selector => document.querySelector(selector);
const params = new URLSearchParams(location.search);
const deferred = params.get('layout') === 'auto';
const messagesDemo = document.documentElement.hasAttribute('data-messages');
const feedMode = params.get('feed') || (messagesDemo ? 'paged' : 'full');
const windowed = feedMode === 'paged' || feedMode === 'measured';
const n = Number(params.get('rows') || location.hash.slice(1) || (messagesDemo ? 3000 : 30));
const count = [30,300,1000,3000].includes(n) || (feedMode === 'paged' && n === 1_000_000) ? n : 30;
const nav = $('nav'), main = $('main'), search = $('#search');
const app = $('#app'), live = $('#live'), menu = $('#menu'), trigger = $('#export');
const titles = ['Overview','Orders','Customers','Products','Analytics','Reports','Messages','Settings','Help'];
const statuses = ['Paid','Pending','Shipped','Refunded'];
const metrics = [
  ['Total revenue','+12.4%',[14,18,16,22,20,26,24,30,28,34,38,44]],
  ['Active users','+4.1%',[20,22,18,24,26,22,28,30,26,32,30,34]],
  ['Conversion','-0.6%',[36,34,38,30,32,28,30,24,26,22,20,18]],
  ['Avg. order','+1.9%',[24,26,22,28,24,30,28,26,32,30,34,32]],
];
const colors = ['#f87171','#fb923c','#fbbf24','#34d399','#22d3ee','#60a5fa','#a78bfa','#f472b6'];
const money = new Intl.NumberFormat('en-US',{style:'currency',currency:'USD'});
const core = createDengCore(bundle);
window.__denguiDebug = command => core.debug(command);
const send = event => core.dispatch({event});
function node(tag, cls, text) {
  const el = document.createElement(tag);
  if (cls) el.className = cls;
  if (text != null) el.textContent = text;
  return el;
}

titles.forEach((title, i) => {
  const b = node('button');
  b.title = title;
  b.setAttribute('aria-label', title);
  b.append(node('i'),node('span','',title));
  if (i === 6) b.append(node('b','','3'));
  b.onclick = () => send(['Navigate', i]);
  nav.append(b);
});
search.oninput = () => send(['Search',search.value]);
live.onclick = () => send('Live');
trigger.onclick = () => send('Menu');
menu.onclick = e => {
  if (e.target.tagName === 'BUTTON') { send('Menu'); trigger.focus(); }
};
document.addEventListener('keydown', e => {
  if (!menu.hidden && e.key === 'Escape') { send('Menu'); trigger.focus(); }
});
document.addEventListener('pointerdown', e => {
  if (!menu.hidden && !menu.contains(e.target) && e.target !== trigger) send('Menu');
});

function avatar(el, name, color) {
  el.style.background = colors[color % colors.length];
  el.textContent = name[0] + name[name.indexOf(' ') + 1];
}
const orderTemplate = $('#order').content.firstElementChild;
const messageTemplate = $('#message').content.firstElementChild;
function createOrder(id, [name,status,progress,cents]) {
  const row = orderTemplate.cloneNode(true);
  const [number,customer,badge,bar,amount] = row.children;
  row.dataset.id = id;
  number.textContent = '#' + (10200 + id);
  avatar(customer.firstElementChild,name,id*5);
  customer.lastElementChild.textContent = name;
  badge.firstElementChild.classList.add('s' + status);
  badge.firstElementChild.textContent = statuses[status];
  bar.firstElementChild.firstElementChild.style.width = progress + '%';
  bar.setAttribute('aria-label',progress + '%');
  amount.textContent = money.format(cents/100);
  return row;
}
function message([name,time,body], i) {
  const row = messageTemplate.cloneNode(true);
  avatar(row.firstElementChild,name,i*3);
  const [who,when,what] = row.lastElementChild.children;
  who.textContent = name;
  when.textContent = time;
  what.textContent = body;
  return row;
}
function showFeed(feed) {
  if (windowed) {
    return bindMeasuredRows(main,{
      index:measured, count:feed.count ?? feed.length, gap:12,
      estimate:w => w < 480 ? 135 : w < 820 ? 101 : 85,
      read: (start,n) => Array.isArray(feed)
        ? feed.slice(start,start+n)
        : core.readRows('feed',start,n,feed.generation).items,
      render:message,
    });
  }
  const batch = document.createDocumentFragment();
  feed.forEach((item,i) => batch.append(message(item,i)));
  main.replaceChildren(batch);
  return null;
}

function overview() {
  main.replaceChildren($('#overview').content.cloneNode(true));
  const numbers = metrics.map(([label,delta,spark]) => {
    const card = node('article','metric',label);
    const value = node('strong'), bars = node('div','spark');
    for (const h of spark) {
      const bar = node('i');
      bar.style.height = h + 'px';
      bars.append(bar);
    }
    card.append(value,node('span', delta.startsWith('-') ? 'delta down' : 'delta',delta),bars);
    $('.metrics').append(card);
    return value;
  });
  const filters = statuses.map((title,i) => {
    const label = node('label'), box = node('input');
    box.type = 'checkbox';
    box.onchange = () => send(['Filter', i]);
    label.append(box,title);
    $('#checks').append(label);
    return box;
  });
  const periods = [...document.querySelectorAll('.segments button')];
  periods.forEach((b,i) => { b.onclick = () => send(['Period', i]); });
  const sort = $('#sort'), compare = $('#compare'), plot = $('#plot'), rows = $('#rows');
  const blocks = deferred ? bindFixedRows(main,rows,52) : null;
  sort.onclick = () => send('Sort');
  compare.onclick = () => send('Compare');
  $('#reset').onclick = () => send('Reset');
  let retained = new Map();
  const update = (m, old, slices, changed) => {
    if (!old || m.mask !== old.mask) filters.forEach((box,i) => { box.checked = !!(m.mask & (1 << i)); });
    if (!old || changed.includes('metrics')) numbers.forEach((v,i) => { v.textContent = slices.metrics[i]; });
    if (!old || changed.includes('chart')) {
      compare.setAttribute('aria-checked',m.compare);
      periods.forEach((b,i) => b.setAttribute('aria-pressed',i === m.period));
      plot.classList.toggle('paired',m.compare);
      plot.replaceChildren(...slices.chart.map(([height,last]) => {
        const slot = node('div','slot'), bar = node('i');
        if (last) {
          const prior = node('i','prior');
          prior.style.height = last + 'px';
          slot.append(prior);
        }
        bar.style.height = height + 'px';
        slot.append(bar);
        return slot;
      }));
    }
    if (!old || m.sorted !== old.sorted) sort.setAttribute('aria-pressed',m.sorted);
    if (!old || changed.includes('rows')) {
      const next = new Map();
      const nodes = slices.rows.map(id => {
        const row = retained.get(id) ?? createOrder(id,slices.catalog[id]);
        next.set(id,row);
        return row;
      });
      if (blocks) blocks.update(nodes);
      else reconcile(rows, nodes);
      retained = next;
    }
  };
  return {update, destroy: () => blocks?.destroy()};
}

let previous, paint;
const jump = $('#jump-form').content.firstElementChild.cloneNode(true);
const position = jump.querySelector('#position');
if (windowed) search.after(jump);
position.max = count;
position.value = count;
jump.querySelector('#size').textContent = ' / ' + count;
function focusMessage(i) {
  const card = paint.scrollToRow(i);
  if (card) {
    card.tabIndex = -1;
    card.focus({preventScroll:true});
  }
  return card !== null;
}
jump.onsubmit = event => {
  event.preventDefault();
  if (paint?.scrollToRow && jump.checkValidity()) focusMessage(position.valueAsNumber-1);
};
if (feedMode === 'paged') {
  window.__denguiFeed = {
    scrollToRow(i,generation) {
      const feed = core.getSlices().feed;
      if (!paint?.scrollToRow || !feed || generation !== feed.generation)
        throw new Error('Missing or stale feed');
      if (!focusMessage(i)) throw new Error('No visible scroll surface');
      position.value = i+1;
      return paint.range();
    },
  };
}
core.subscribe((m,{slices,changedSlices}) => {
  const switched = previous?.page !== m.page;
  if (switched) {
    paint?.destroy();
    $('h1').textContent = titles[m.page];
    [...nav.children].forEach((b,i) => b.setAttribute('aria-current',i === m.page ? 'page' : 'false'));
    paint = null;
    if (windowed) {
      search.hidden = m.page === 6;
      jump.hidden = !search.hidden;
    }
    if (m.page === 0) paint = overview();
    else if (m.page === 6) paint = showFeed(slices.feed);
    else main.replaceChildren(node('p','empty','Nothing here yet'));
    main.scrollTop = 0;
  }
  if (previous?.menu !== m.menu) {
    trigger.setAttribute('aria-expanded',m.menu);
    menu.hidden = !m.menu;
  }
  if (previous?.live !== m.live) live.setAttribute('aria-checked',m.live);
  if (search.value !== m.search) search.value = m.search;
  paint?.update?.(m, switched ? null : previous, slices, changedSlices);
  previous = m;
});

function start() {
  bundle.configureFeed(count,feedMode === 'paged',messagesDemo);
  core.start();
  if (messagesDemo) nav.children[6].scrollIntoView({block:'nearest',inline:'nearest'});
}
if (!params.has('auto')) start();
