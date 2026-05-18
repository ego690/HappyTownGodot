import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const godotRoot = repoRoot;
const exportDir = path.join(godotRoot, 'exports');
const outputPath = path.join(godotRoot, 'data', 'manifests', 'export_audit.json');
const smokePath = path.join(godotRoot, 'data', 'manifests', 'export_smoke.json');

const files = [];
const isStableExportArtifact = (filePath) => {
  const normalized = filePath.replaceAll('\\', '/').toLowerCase();
  if (normalized.includes('~') || normalized.endsWith('.tmp')) return false;
  return ['.exe', '.pck', '.zip', '.html', '.wasm', '.js'].some((ext) => normalized.endsWith(ext));
};

const walk = (dir) => {
  if (!fs.existsSync(dir)) return;
  for (const dirent of fs.readdirSync(dir, { withFileTypes: true })) {
    const fullPath = path.join(dir, dirent.name);
    if (dirent.isDirectory()) {
      walk(fullPath);
      continue;
    }
    if (!isStableExportArtifact(fullPath)) continue;
    const stat = fs.statSync(fullPath);
    files.push({
      path: path.relative(godotRoot, fullPath).replaceAll('\\', '/'),
      bytes: stat.size,
      mb: Number((stat.size / 1024 / 1024).toFixed(3)),
    });
  }
};

walk(exportDir);

const exe = files.find((file) => file.path.toLowerCase().endsWith('.exe'));
const webHtml = files.find((file) => file.path.toLowerCase() === 'exports/web/index.html');
const webWasm = files.find((file) => file.path.toLowerCase().startsWith('exports/web/') && file.path.toLowerCase().endsWith('.wasm'));
const webJs = files.find((file) => file.path.toLowerCase().startsWith('exports/web/') && file.path.toLowerCase().endsWith('.js'));
const totalBytes = files.reduce((sum, file) => sum + file.bytes, 0);
const smoke = fs.existsSync(smokePath)
  ? JSON.parse(fs.readFileSync(smokePath, 'utf8'))
  : {};
const audit = {
  generated_at: new Date().toISOString(),
  export_dir: 'exports',
  files,
  windows_exe_found: Boolean(exe),
  runnable_export_present: Boolean(exe && exe.bytes > 0),
  web_export: {
    html_found: Boolean(webHtml),
    wasm_found: Boolean(webWasm),
    js_found: Boolean(webJs),
    runnable_export_present: Boolean(webHtml && webWasm && webJs),
    note: webHtml
      ? 'Web export artifacts exist under exports/web.'
      : 'No Web export artifact was found. Run the Web preset after installing matching Godot Web export templates.',
  },
  export_smoke: smoke,
  export_smoke_passed: Boolean(smoke.ok),
  exported_build_size: {
    bytes: totalBytes,
    mb: Number((totalBytes / 1024 / 1024).toFixed(3)),
  },
  status: exe ? 'present' : 'missing',
  note: exe
    ? 'Windows export artifact exists. export_smoke records content, save, and audio runtime checks when available.'
    : 'No Windows export artifact was found. Install Godot export templates for the pinned version and rerun the Windows Desktop export preset.',
};

fs.mkdirSync(path.dirname(outputPath), { recursive: true });
fs.writeFileSync(outputPath, `${JSON.stringify(audit, null, 2)}\n`, 'utf8');
console.log(`Wrote ${path.relative(repoRoot, outputPath)} (${audit.status})`);
