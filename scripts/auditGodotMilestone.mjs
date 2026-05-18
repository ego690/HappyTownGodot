import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const todoPath = path.join(repoRoot, 'docs', 'godot-port', '05-detailed-todo.md');
const manifestDir = path.join(repoRoot, 'data', 'manifests');
const outputPath = path.join(manifestDir, 'milestone_audit.json');

const readJson = (name, fallback = {}) => {
  const filePath = path.join(manifestDir, name);
  if (!fs.existsSync(filePath)) return fallback;
  return JSON.parse(fs.readFileSync(filePath, 'utf8'));
};

const todoText = fs.readFileSync(todoPath, 'utf8');
const todoLines = todoText.split(/\r?\n/);
const trackedItems = [];
let section = '';
let inBody = false;
for (const line of todoLines) {
  const heading = line.match(/^##+\s+(.+)$/);
  if (heading) {
    section = heading[1].trim();
    inBody = true;
  }
  const item = line.match(/^- \[( |x|!|~)\]\s+(.+)$/);
  if (!inBody) continue;
  if (!item) continue;
  trackedItems.push({
    status: item[1],
    text: item[2],
    section,
  });
}

const isDeferredWorldMap = (item) => /world map|world tile|chapter definitions|encounter definitions|reward tables|world pressure|WorldMap|tile types|seeded generation|main path|branch placement|validation checks|deterministic fixture|player position|revealed cells|visited cells|completed cells|claimed rewards|selected move mode|roller progress|chapter|world grid|terrain tiles|POI icons|fog|completed state|player marker|move targets|front pressure|tile tooltip|move mode|move target|Move player|Reveal around player|empty tile|chest|lookout|choice event|Launch encounter|Complete encounter|Advance chapter|world run/i.test(`${item.section} ${item.text}`);
const isOptionalWeb = (item) => /Web export|browser|Web build|audio unlock|Web export screenshot/i.test(`${item.section} ${item.text}`);
const isKnownDirtyStatus = (item) => /git status/i.test(item.text);

const openItems = trackedItems.filter((item) => item.status !== 'x');
const blockingCoreItems = openItems.filter((item) => (
  item.status !== '!' &&
  !isDeferredWorldMap(item) &&
  !isOptionalWeb(item) &&
  !isKnownDirtyStatus(item)
));

const importAudit = readJson('import_audit.json');
const sizeAudit = readJson('package_size_audit.json');
const uiAudit = readJson('ui_scene_audit.json');
const exportAudit = readJson('export_audit.json');
const visualSmoke = readJson('visual_smoke.json');

const checks = {
  no_blocking_core_todo_items: blockingCoreItems.length === 0,
  import_audit_present: Object.keys(importAudit).length > 0,
  size_audit_present: Object.keys(sizeAudit).length > 0,
  ui_static_audit_passed: Boolean(uiAudit.text_clipping_static_check && uiAudit.button_hit_area_static_check && uiAudit.board_framing_static_check),
  visual_smoke_passed: Boolean(visualSmoke.ok),
  windows_export_present: Boolean(exportAudit.windows_exe_found && exportAudit.runnable_export_present),
  export_smoke_passed: Boolean(exportAudit.export_smoke_passed),
};

const audit = {
  generated_at: new Date().toISOString(),
  status: Object.values(checks).every(Boolean) ? 'ready_without_deferred_scope' : 'needs_attention',
  checks,
  todo_counts: {
    total: trackedItems.length,
    done: trackedItems.filter((item) => item.status === 'x').length,
    deferred_or_decision: trackedItems.filter((item) => item.status === '!').length,
    not_started: trackedItems.filter((item) => item.status === ' ').length,
    in_progress: trackedItems.filter((item) => item.status === '~').length,
  },
  deferred_scope: {
    world_map_items: openItems.filter(isDeferredWorldMap).map((item) => ({ section: item.section, text: item.text, status: item.status })),
    web_export_items: openItems.filter(isOptionalWeb).map((item) => ({ section: item.section, text: item.text, status: item.status })),
    git_status_item: openItems.filter(isKnownDirtyStatus).map((item) => ({ section: item.section, text: item.text, status: item.status })),
  },
  blocking_core_items: blockingCoreItems.map((item) => ({ section: item.section, text: item.text, status: item.status })),
};

fs.mkdirSync(path.dirname(outputPath), { recursive: true });
fs.writeFileSync(outputPath, `${JSON.stringify(audit, null, 2)}\n`, 'utf8');
console.log(`Wrote ${path.relative(repoRoot, outputPath)} (${audit.status})`);
