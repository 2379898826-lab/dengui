import * as bundle from './bundle.js';
import { createDengCore } from './deng-core.js';
import { mountSemantic } from './deng-semantic.js';

export const core = createDengCore(bundle);
export const journal = mountSemantic(document.querySelector('#app'), core, 'journal');
core.startBrowser();
const sample = /^#sample-history(?:\/(\d+))?$/.exec(location.hash);
if (sample) {
  for (const id of ['entries','example']) {
    journal.command({cmd:'activate', id, rev:journal.inspect().rev});
  }
  const {count,generation} = core.getSlices().entries;
  const n = Number(sample[1]);
  if (n > 0 && n <= count) {
    const address = {key:'entries', index:count-n, generation};
    const row = journal.command({cmd:'row_control', ...address});
    if (row.ok) journal.command({cmd:'activate_row', ...address, id:row.control.id, rev:row.rev});
  }
}
