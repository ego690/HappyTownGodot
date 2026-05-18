import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');
const godotRoot = repoRoot;
const assetsRoot = path.join(godotRoot, 'assets');
const outputPath = path.join(godotRoot, 'data', 'manifests', 'package_size_audit.json');

const categories = new Map();
const largest = [];

const addFile = (filePath) => {
  const rel = path.relative(assetsRoot, filePath).replaceAll('\\', '/');
  const category = rel.split('/')[0] || 'root';
  const stat = fs.statSync(filePath);
  const entry = {
    path: `res://assets/${rel}`,
    bytes: stat.size,
    mb: Number((stat.size / 1024 / 1024).toFixed(3)),
  };
  const current = categories.get(category) || { bytes: 0, count: 0 };
  current.bytes += stat.size;
  current.count += 1;
  categories.set(category, current);
  largest.push(entry);
};

const walk = (dir) => {
  if (!fs.existsSync(dir)) return;
  for (const dirent of fs.readdirSync(dir, { withFileTypes: true })) {
    const fullPath = path.join(dir, dirent.name);
    if (dirent.isDirectory()) {
      walk(fullPath);
    } else if (!dirent.name.endsWith('.import')) {
      addFile(fullPath);
    }
  }
};

walk(assetsRoot);
largest.sort((a, b) => b.bytes - a.bytes);

const categorySummary = Object.fromEntries(
  [...categories.entries()]
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([category, value]) => [category, {
      count: value.count,
      bytes: value.bytes,
      mb: Number((value.bytes / 1024 / 1024).toFixed(3)),
    }]),
);

const audioFiles = largest.filter((entry) => /\.(wav|mp3|ogg)$/i.test(entry.path));
const textureFiles = largest.filter((entry) => /\.(png|jpg|jpeg|webp)$/i.test(entry.path));
const totalBytes = largest.reduce((sum, entry) => sum + entry.bytes, 0);

const audit = {
  generated_at: new Date().toISOString(),
  total: {
    files: largest.length,
    bytes: totalBytes,
    mb: Number((totalBytes / 1024 / 1024).toFixed(3)),
  },
  by_category: categorySummary,
  largest_files: largest.slice(0, 20),
  largest_audio_files: audioFiles.slice(0, 10),
  largest_texture_files: textureFiles.slice(0, 10),
  decisions: {
    convert_long_wav_to_ogg: audioFiles.some((entry) => entry.bytes > 8 * 1024 * 1024),
    downscale_preview_textures: textureFiles.some((entry) => entry.path.includes('preview') && entry.bytes > 2 * 1024 * 1024),
  },
};

fs.mkdirSync(path.dirname(outputPath), { recursive: true });
fs.writeFileSync(outputPath, `${JSON.stringify(audit, null, 2)}\n`, 'utf8');
console.log(`Wrote ${path.relative(repoRoot, outputPath)} (${audit.total.mb} MB assets)`);
