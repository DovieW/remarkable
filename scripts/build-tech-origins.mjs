#!/usr/bin/env node
// Generates immutable bundle resources only; authored content stays in source modules.
import { mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import '../src/paper-arcade/content/tech-origins/car.mjs';
import '../src/paper-arcade/content/tech-origins/computer.mjs';
import '../src/paper-arcade/content/tech-origins/science.mjs';
import '../src/paper-arcade/content/tech-origins/telephone.mjs';
import '../src/paper-arcade/content/tech-origins/light.mjs';
import '../src/paper-arcade/content/tech-origins/refrigerator.mjs';
import '../src/paper-arcade/content/tech-origins/camera.mjs';
import '../src/paper-arcade/content/tech-origins/airplane.mjs';
import '../src/paper-arcade/content/tech-origins/press.mjs';
import { milestones, sources, stories } from '../src/paper-arcade/content/tech-origins/model.mjs';
import { validate } from '../src/paper-arcade/content/tech-origins/validate.mjs';
const order = ['car', 'airplane', 'camera', 'telephone', 'computer', 'refrigerator', 'light', 'press'];
stories.sort((a, b) => order.indexOf(a.id) - order.indexOf(b.id));
validate({ milestones, sources, stories });
const output = fileURLToPath(new URL('../build/tech-origins/', import.meta.url));
await mkdir(output, { recursive: true });
await writeFile(`${output}catalog.json`, JSON.stringify({ version: 1, sources, milestones, stories }));
console.log(`Tech Origins: ${stories.length} stories, ${Object.keys(milestones).length} milestones bundled.`);
