// SPDX-License-Identifier: GPL-2.0-or-later
.pragma library
var cached=null
function load(url){
    if(cached)return cached
    var request=new XMLHttpRequest()
    request.open("GET",url,false);request.send()
    try{cached=JSON.parse(request.responseText)}catch(e){cached={stories:[],milestones:{},sources:{}}}
    return cached
}
function story(data,id){for(var i=0;i<data.stories.length;i++)if(data.stories[i].id===id)return data.stories[i];return {chapters:[]}}
function context(story,id){
    for(var c=0;c<story.chapters.length;c++)for(var n=0;n<story.chapters[c].cards.length;n++)if(story.chapters[c].cards[n].id===id)return story.chapters[c].cards[n]
    return {}
}
