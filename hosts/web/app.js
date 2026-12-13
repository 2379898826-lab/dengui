import * as bundle from './bundle.js';
import { createDengCore } from './deng-core.js';
import { mountSemantic } from './deng-semantic.js';

const root = document.querySelector('main[data-slice]');
export const core = createDengCore(bundle);
export const screen = mountSemantic(root, core, root.dataset.slice);
const unbind = core.startBrowser(null, {manageDocument:true});
export function destroy() {
  unbind();
  screen.destroy();
}
