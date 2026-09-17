// SPDX-License-Identifier: GPL-2.0-or-later
import assert from 'node:assert/strict';
export function validate({milestones,sources,stories},expectedStories=8) {
  const ids=new Set();
  assert.equal(stories.length,expectedStories,'story count');
  const text=(v,min,max,label)=>{assert.equal(typeof v,'string',label);const n=v.trim().split(/\s+/u).length;assert(n>=min&&n<=max,`${label}: ${n} words (expected ${min}–${max})`);assert(!/TODO|TBD|placeholder/iu.test(v),label);};
  for(const story of stories){
    assert(!ids.has(story.id));ids.add(story.id);assert.equal(story.chapters.length,4,story.id);
    text(story.summary,6,45,story.id+' summary');text(story.epilogue,30,120,story.id+' epilogue');
    const cards=new Set();
    for(const chapter of story.chapters){
      assert.equal(chapter.cards.length,6,story.id+' '+chapter.title);
      for(const card of chapter.cards){assert(milestones[card.id],card.id);assert(!cards.has(card.id),story.id+' duplicate '+card.id);cards.add(card.id);text(card.why,25,55,story.id+'/'+card.id+' relevance');text(card.relation,1,4,card.id+' relation');}
    }
    assert.equal(cards.size,24);
  }
  for(const [id,m] of Object.entries(milestones)){
    assert.equal(id,m.id);assert(Number.isInteger(m.earliest)&&Number.isInteger(m.latest)&&m.earliest<=m.latest,id+' date');
    assert(m.earliest>=-50000&&m.latest<=2026,id+' bounds');text(m.title,1,9,id+' title');text(m.date,2,16,id+' date label');
    text(m.what,25,45,id+' definition');text(m.more,90,170,id+' explanation');
    assert(!/\b\d{3,4}\b|\bBCE\b|\bcentur/iu.test(m.what),id+' answer leaked in definition');
    assert(Array.isArray(m.sources)&&m.sources.length>0,id+' sources');for(const ref of m.sources)assert(sources[ref],id+' missing source '+ref);
  }
  for(const [id,source] of Object.entries(sources)){assert(source.publisher&&source.title,id);const url=new URL(source.url);assert.equal(url.protocol,'https:',id);assert(!url.username&&!url.password,id);}
}
