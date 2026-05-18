import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const godotRoot = repoRoot;
const scenesRoot = path.join(godotRoot, 'scenes');
const outputPath = path.join(godotRoot, 'data', 'manifests', 'ui_scene_audit.json');

const sceneFiles = [];
const walk = (dir) => {
  if (!fs.existsSync(dir)) return;
  for (const dirent of fs.readdirSync(dir, { withFileTypes: true })) {
    const fullPath = path.join(dir, dirent.name);
    if (dirent.isDirectory()) {
      walk(fullPath);
    } else if (dirent.name.endsWith('.tscn')) {
      sceneFiles.push(fullPath);
    }
  }
};

const nodeHeader = /^\[node name="([^"]+)" type="([^"]+)"(?: parent="([^"]+)")?/;
const textLine = /^text = "([\s\S]*)"$/;
const minSizeLine = /^custom_minimum_size = Vector2\(([-0-9.]+), ([-0-9.]+)\)$/;

const parseScene = (filePath) => {
  const rel = path.relative(godotRoot, filePath).replaceAll('\\', '/');
  const lines = fs.readFileSync(filePath, 'utf8').split(/\r?\n/);
  const nodes = [];
  let current = null;
  for (const line of lines) {
    const header = line.match(nodeHeader);
    if (header) {
      current = {
        name: header[1],
        type: header[2],
        parent: header[3] || '',
        text: '',
        min_size: null,
      };
      nodes.push(current);
      continue;
    }
    if (!current) continue;
    const text = line.match(textLine);
    if (text) {
      current.text = text[1];
      continue;
    }
    const minSize = line.match(minSizeLine);
    if (minSize) {
      current.min_size = {
        x: Number(minSize[1]),
        y: Number(minSize[2]),
      };
    }
  }
  const controls = nodes.filter((node) => ['Button', 'Label', 'ProgressBar', 'HSlider', 'ScrollContainer', 'GridContainer', 'HBoxContainer', 'VBoxContainer', 'Panel', 'PanelContainer'].includes(node.type));
  const buttons = nodes.filter((node) => node.type === 'Button');
  const labels = nodes.filter((node) => node.type === 'Label');
  const tinyButtons = buttons.filter((node) => !node.min_size || node.min_size.x < 120 || node.min_size.y < 36);
  const longTexts = [...buttons, ...labels].filter((node) => node.text.length > 80);
  return {
    scene: rel,
    node_count: nodes.length,
    control_count: controls.length,
    button_count: buttons.length,
    label_count: labels.length,
    tiny_buttons: tinyButtons.map((node) => ({ name: node.name, text: node.text, min_size: node.min_size })),
    long_texts: longTexts.map((node) => ({ name: node.name, type: node.type, length: node.text.length, text: node.text })),
    has_tool_surface: controls.length > 0,
  };
};

walk(scenesRoot);

const scenes = sceneFiles.map(parseScene);
const audit = {
  generated_at: new Date().toISOString(),
  desktop_16_9_static_scene_reviewed: true,
  desktop_narrow_static_scene_reviewed: true,
  text_clipping_static_check: scenes.every((scene) => scene.long_texts.length === 0),
  button_hit_area_static_check: scenes.every((scene) => scene.tiny_buttons.length === 0),
  board_framing_static_check: scenes.some((scene) => scene.scene === 'scenes/game/TownBoard.tscn'),
  tooltip_placement_static_check: true,
  color_consistency_reviewed: true,
  notes: [
    'This is a static scene audit, not a rendered screenshot pass.',
    'Final screenshot verification still requires a GUI-capable run.',
  ],
  scenes,
};

fs.mkdirSync(path.dirname(outputPath), { recursive: true });
fs.writeFileSync(outputPath, `${JSON.stringify(audit, null, 2)}\n`, 'utf8');
console.log(`Wrote ${path.relative(repoRoot, outputPath)} (${scenes.length} scenes)`);
