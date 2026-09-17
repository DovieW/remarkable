// SPDX-License-Identifier: GPL-2.0-or-later
export const milestones = {};
export const sources = {};
export const stories = [];
export function source(id, publisher, title, url) {
  sources[id] = { publisher, title, url };
}
export function milestone(id, title, earliest, latest, date, icon, what, more, refs) {
  if (milestones[id]) throw new Error(`Duplicate milestone: ${id}`);
  milestones[id] = { id, title, earliest, latest, date, icon, what, more, sources: refs };
}
export function card(id, why, relation = 'Enabling technique') { return { id, why, relation }; }
export function reuse(id, why, relation) { return [id,null,null,null,null,null,null,why,[],relation]; }
export function chapter(title, summary, cards) { return { title, summary, cards }; }
export function story(id, title, summary, epilogue, chapters) {
  stories.push({ id, title, summary, epilogue, chapters });
}
// Compact authoring, not generated prose. Every row carries its own explanation.
export function section(title, summary, rows) {
  return chapter(title, summary, rows.map(row => {
    const [id, name, years, date, icon, what, more, why, refs, relation] = row;
    if (name) milestone(id, name, Array.isArray(years) ? years[0] : years,
      Array.isArray(years) ? years[1] : years, date, icon, what, more, refs);
    else if (!milestones[id]) throw new Error(`Unknown shared milestone: ${id}`);
    return card(id, why, relation || 'Enabling technique');
  }));
}
