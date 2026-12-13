// Each element is a stable identity, supplied exactly once by the caller.
// Keep the longest subsequence in DOM order, so removing a filter match
// doesn't move all later siblings. No DOM reads that trigger layout.
export function reconcile(parent, next) {
  const old = parent.children;
  let start = 0, end = next.length, stop = old.length;
  while (start < end && start < stop && next[start] === old[start]) start++;
  while (start < end && start < stop && next[end - 1] === old[stop - 1]) { end--; stop--; }
  if (start === end) {
    if (start === stop) return;
    if (!next.length) parent.replaceChildren();
    else while (stop > start) old[--stop].remove();
    return;
  }
  if (start === stop) {
    const batch = parent.ownerDocument.createDocumentFragment();
    for (let i = start; i < end; i++) batch.append(next[i]);
    parent.insertBefore(batch, next[end] ?? null);
    return;
  }

  const positions = new Map();
  for (let i = start; i < stop; i++) positions.set(old[i], i);
  const tails = [], links = new Int32Array(end - start);
  const ranks = new Int32Array(end - start);
  for (let i = start; i < end; i++) {
    const rank = positions.get(next[i]);
    if (rank === undefined) continue;
    positions.delete(next[i]);
    let lo = 0, hi = tails.length;
    while (lo < hi) {
      const mid = (lo + hi) >>> 1;
      if (ranks[tails[mid] - start] < rank) lo = mid + 1;
      else hi = mid;
    }
    links[i - start] = lo ? tails[lo - 1] : -1;
    ranks[i - start] = rank;
    tails[lo] = i;
  }
  for (const removed of positions.keys()) removed.remove();
  let keep = tails.at(-1) ?? -1;
  for (let i = end - 1; i >= start; i--) {
    if (i === keep) { keep = links[i - start]; continue; }
    const node = next[i], anchor = next[i + 1] ?? null;
    if (parent.moveBefore && node.parentNode === parent) parent.moveBefore(node, anchor);
    else parent.insertBefore(node, anchor);
  }
}

// Opt-in for a dedicated fixed-height list. All rows stay in the DOM and in
// reading order. The browser may defer layout/paint inside distant blocks.
// Each element's outer height, including spacing, must equal rowHeight.
export function reconcileFixedRows(parent, next, rowHeight, blockSize = 32) {
  if (!Number.isFinite(rowHeight) || rowHeight <= 0 || !Number.isSafeInteger(blockSize) || blockSize < 1) {
    throw new RangeError('Expected positive row height and integer block size');
  }
  const count = Math.ceil(next.length / blockSize);
  while (parent.childElementCount < count) {
    const block = parent.ownerDocument.createElement('div');
    block.setAttribute('role', 'presentation');
    block.style.contentVisibility = 'auto';
    parent.append(block);
  }
  // Reparent surviving rows before pruning their old blocks. Atomic moves
  // preserve focus and state when a sort crosses a block boundary.
  if (parent.moveBefore) {
    for (let i = 0; i < next.length; i++) {
      const row = next[i];
      if (!row.parentNode) continue;
      const block = parent.children[Math.floor(i / blockSize)];
      if (row.parentNode !== block && row.isConnected === parent.isConnected) {
        block.moveBefore(row, null);
      }
    }
  }
  for (let i = 0; i < count; i++) {
    const block = parent.children[i];
    const rows = next.slice(i * blockSize, (i + 1) * blockSize);
    block.style.height = rows.length * rowHeight + 'px';
    reconcile(block, rows);
  }
  while (parent.childElementCount > count) parent.lastElementChild.remove();
}

// A distant jump can reach a skipped subtree before the browser's automatic
// visibility check. Eagerly activate intersecting blocks in the scroll event
// so the new viewport is already hit-testable at the next animation callback.
export function bindFixedRows(port, parent, rowHeight, blockSize = 32) {
  let active = new Set();
  function refresh() {
    const top = port.getBoundingClientRect().top + port.clientTop - parent.getBoundingClientRect().top;
    const height = rowHeight * blockSize;
    const lo = Math.max(0, Math.floor(top / height));
    const hi = Math.min(parent.childElementCount, Math.ceil((top + port.clientHeight) / height));
    const visible = new Set();
    for (let i = lo; i < hi; i++) {
      const block = parent.children[i];
      visible.add(block);
      if (!active.has(block)) block.style.contentVisibility = 'visible';
    }
    for (const block of active) if (!visible.has(block)) block.style.contentVisibility = 'auto';
    active = visible;
  }
  const observer = new ResizeObserver(refresh);
  observer.observe(port);
  observer.observe(parent);
  port.addEventListener('scroll',refresh,{passive:true});
  return {
    update(next) {
      reconcileFixedRows(parent,next,rowHeight,blockSize);
      refresh();
    },
    destroy() {
      observer.disconnect();
      port.removeEventListener('scroll',refresh);
      for (const block of active) block.style.contentVisibility = 'auto';
      active.clear();
    },
  };
}

// One immutable, ordered source per binding. The port owns its scroll axis.
// The optional mount is its final in-flow child, after a scrolling header.
// Native text layout supplies measurements, MoonBit owns prefix sums, anchor
// restoration and physical scrollbar compression. Rows must have no margins.
export function bindMeasuredRows(port, {
  index, count, read, render, estimate = 80, gap = 0, overscan = 4, extentLimit = 8000000, initialAnchor,
  mount = port, initialHeaderScroll,
}) {
  if (mount !== port && mount.parentElement !== port) {
    throw new Error('Expected a measured list inside the scroll port');
  }
  if (!Number.isInteger(count) || count < 0 || count > 2147483647 ||
      !Number.isInteger(overscan) || overscan < 0 || overscan > 2147483647 ||
      !Number.isFinite(gap) || gap < 0 || !Number.isFinite(extentLimit) || extentLimit < 1) {
    throw new RangeError('Invalid measured list dimensions');
  }
  const doc = port.ownerDocument;
  const surface = doc.createElement('div'), block = doc.createElement('div');
  surface.style.cssText = 'position:relative;overflow:clip;overflow-anchor:none';
  // A sheet capped by max-height has no intrinsic height until its first
  // measurement. Seed only the scroll extent. The first refresh replaces
  // the estimate with the index's actual (possibly compressed) extent.
  if (mount === port && Number.isFinite(estimate) && estimate > 0) {
    surface.style.height = Math.min(extentLimit, count * (estimate + gap)) + 'px';
  }
  block.style.cssText = 'position:absolute;inset-inline:0;top:0;display:grid;grid-template-columns:minmax(0,1fr)';
  block.style.rowGap = gap + 'px';
  block.setAttribute('role','list');
  surface.append(block);
  let rows, width, height, anchor = initialAnchor, current, disposed = false, pending = 0;
  let settledTop, origin = 0;
  let mounted = new Map();
  function scheduleMeasure() {
    if (!disposed && !pending) pending = requestAnimationFrame(() => { pending = 0; refresh(true); });
  }
  // A resize may add observed rows. Do this outside observer delivery so the
  // new observations do not create a ResizeObserver notification loop.
  const observer = new ResizeObserver(scheduleMeasure);

  function fill(w, replacing) {
    const next = new Map();
    for (let i = w.start; i < w.end;) {
      if (!replacing && mounted.has(i)) { next.set(i,mounted.get(i)); i++; continue; }
      const start = i;
      while (i < w.end && i - start < 100 && (replacing || !mounted.has(i))) i++;
      const data = read(start,i-start);
      if (!Array.isArray(data) || data.length !== i-start) throw new Error('Incomplete row range');
      data.forEach((item,j) => {
        const id = start+j, previous = mounted.get(id);
        const row = render(item,id,previous);
        if (!previous || row !== previous) {
          row.setAttribute('role','listitem');
          row.setAttribute('aria-posinset',id+1);
          row.setAttribute('aria-setsize',count);
        }
        next.set(id,row);
      });
    }
    let kept = 0;
    for (const [id,row] of mounted) {
      if (next.get(id) === row) kept++;
      else observer.unobserve(row);
    }
    if (!kept && block.childElementCount) {
      const content = doc.createDocumentFragment();
      for (const row of next.values()) content.append(row);
      block.replaceChildren(content);
    } else if (kept !== next.size || kept !== mounted.size) {
      reconcile(block,Array.from(next.values()));
    }
    // Measure the same box as getBoundingClientRect, including padding.
    for (const [id,row] of next) if (mounted.get(id) !== row) observer.observe(row,{box:'border-box'});
    mounted = next;
  }

  function capture() {
    // At the physical end the browser can round scrollTop to a device
    // pixel while the measured extent still has a fraction of a CSS pixel.
    const y = Math.max(0, port.scrollTop - origin);
    const end = current && current.extent - height;
    const atEnd = y > 0 && end > 0 && Math.abs(y-end) <= 1;
    return index.anchor(rows,atEnd ? end : y,height,extentLimit,gap);
  }

  function refresh(remeasure = false, target, previous) {
    if (disposed || !port.clientHeight || !surface.clientWidth) return;
    const style = getComputedStyle(port);
    const viewport = port.clientHeight - parseFloat(style.paddingTop) - parseFloat(style.paddingBottom);
    if (viewport <= 0) return;
    const previousOrigin = origin;
    const top = port.scrollTop;
    if (mount !== port) {
      origin = Math.max(0, mount.getBoundingClientRect().top - port.getBoundingClientRect().top
        + top - port.clientTop - parseFloat(style.paddingTop));
    }
    // At multi-million-pixel scroll offsets getBoundingClientRect can
    // lose fractions of a pixel. A changing origin is not a port resize.
    // Never restore a previous anchor over an explicit scrollbar jump.
    const resized = width !== surface.clientWidth || height !== viewport;
    // A scrollbar can appear on initial fill. If the first scroll arrives
    // before ResizeObserver, capture that new position against the old
    // index before replacing it with estimates for the new width.
    const requested = !remeasure && resized && rows && top !== settledTop ? capture() : undefined;
    // Preserve the physical position within a visible header. Once the
    // header scrolls away, preserve the logical row even if the grid reflows.
    const headerTop = mount === port || target ? undefined
      : settledTop === undefined ? (initialHeaderScroll ?? (initialAnchor ? undefined : top))
      : top < (top === settledTop ? previousOrigin : origin) ? top : undefined;
    if (width !== surface.clientWidth || previous) {
      const nextWidth = surface.clientWidth;
      const h = typeof estimate === 'function' ? estimate(nextWidth) : estimate;
      if (!Number.isFinite(h) || h <= 0 || h + gap > 2147483647) throw new RangeError('Invalid estimated height');
      rows = index.newIndex(count,h+gap);
      width = nextWidth;
    }
    height = viewport;
    // The browser rounds scrollTop to a device pixel. With compression this
    // can represent many logical pixels. Keep the exact anchor through our
    // own scroll events and ResizeObserver callbacks until the user moves.
    const pinned = target ?? requested ?? (anchor && (resized || top === settledTop) ? anchor : capture());
    let scroll = index.restore(rows,pinned,height,extentLimit);
    // Fit again if the initial estimate left room for more items. Yield for
    // hostile estimates instead of blocking the main thread indefinitely.
    for (let pass=0; pass<8; pass++) {
      // For a replacement the previous window already contains fresh
      // rows. Measure these before asking the index for the exact range.
      const seed = pass === 0 && previous;
      const w = seed ? previous : JSON.parse(index.windowFor(rows,scroll,height,overscan,extentLimit));
      const changed = !current || current.start !== w.start || current.end !== w.end;
      if (changed && !seed) fill(w, false);
      current = w;
      let dirty = false;
      if (changed || (pass === 0 && (resized || remeasure))) {
        for (const [i,row] of mounted) {
          const measured = row.getBoundingClientRect().height + (i+1 === count ? 0 : gap);
          if (index.measure(rows,i,measured)) dirty = true;
        }
      }
      if (!dirty && !seed) break;
      scroll = index.restore(rows,pinned,height,extentLimit);
      if (pass === 7) scheduleMeasure();
    }
    surface.style.height = current.extent + 'px';
    const physical = headerTop === undefined ? origin + scroll : Math.min(origin, headerTop);
    if (Math.abs(port.scrollTop-physical) > 0.5) port.scrollTop = physical;
    settledTop = port.scrollTop;
    const offset = current.offset + (Math.max(0, settledTop - origin) - scroll);
    block.style.transform = 'translateY(' + offset + 'px)';
    anchor = index.anchor(rows,scroll,height,extentLimit,gap);
  }
  function onScroll() { refresh(); }
  // Always reread the visible window and reset the height index. The new
  // renderer can keep a previous element at the same index after checking
  // the fresh data. Rows outside the window have no retained DOM or data.
  function replaceData(nextRead, nextRender) {
    if (disposed) throw new Error('List has been destroyed');
    read = nextRead;
    render = nextRender;
    const previous = current;
    // Stage row changes alongside any header changes before a layout
    // read. Otherwise a single step can force two synchronous layouts.
    if (previous) fill(previous, true);
    current = undefined;
    refresh(true, undefined, previous);
    // A hidden port cannot measure. Never leave stale controls attached
    // until the observer reports its next nonempty size.
    if (!current) {
      width = undefined;
      for (const row of mounted.values()) observer.unobserve(row);
      mounted.clear();
      block.replaceChildren();
    }
  }
  function scrollToRow(i) {
    if (disposed) throw new Error('List has been destroyed');
    if (!Number.isInteger(i) || i < 0 || i >= count) throw new RangeError('Invalid row index');
    refresh(true,index.anchorAt(i));
    return mounted.get(i) ?? null;
  }
  function destroy() {
    disposed = true;
    observer.disconnect();
    port.removeEventListener('scroll',onScroll);
    if (pending) cancelAnimationFrame(pending);
    mounted.clear();
    surface.remove();
  }
  mount.replaceChildren(surface);
  try { refresh(true); } catch (e) { destroy(); throw e; }
  port.addEventListener('scroll',onScroll,{passive:true});
  observer.observe(port);
  if (mount !== port) {
    for (let sibling = mount.previousElementSibling; sibling; sibling = sibling.previousElementSibling) {
      observer.observe(sibling, {box:'border-box'});
    }
  }
  return { destroy, replaceData, scrollToRow, refresh: () => refresh(true), range: () => current && {...current},
    anchor: () => anchor,
    headerScroll: () => settledTop < origin ? settledTop : undefined };
}
