// SPDX-License-Identifier: GPL-2.0-or-later
.pragma library
var names=["Forest","Village","Field","Water"]
function edge(pattern,rotation,side){if(pattern<4)return pattern;var primary=Math.floor((pattern-4)/3),secondary=(primary+1+(pattern-4)%3)%4;return (side-rotation+6)%6<4?primary:secondary}
function edges(pattern,rotation){var result=[];for(var s=0;s<6;s++)result.push(pattern<0?-1:edge(pattern,rotation,s));return result}
function title(pattern){return pattern<4?names[pattern]:names[Math.floor((pattern-4)/3)]+" / "+names[(Math.floor((pattern-4)/3)+1+(pattern-4)%3)%4]}
// Display-only prediction. The native engine independently validates and scores
// every placement; parity with its fixtures is exercised by the QML suite.
function preview(game,cell,slot,rotation){
    var cells=game.cells||[],goals=game.objectives||[]
    if(!cells[cell]||!cells[cell].legal||slot<0||slot>2)return {legal:false,points:0,progress:[]}
    var tiles=cells.map(function(c){return c.edges.slice()}),locations={},dq=[1,0,-1,-1,0,1],dr=[0,1,1,0,-1,-1]
    for(var i=0;i<cells.length;i++)locations[cells[i].q+","+cells[i].r]=i
    function neighbor(index,side){var c=cells[index],n=locations[(c.q+dq[side])+","+(c.r+dr[side])];return n===undefined?-1:n}
    tiles[cell]=edges(game.offer[slot],rotation)
    var matches=0
    for(var s=0;s<6;s++){var n=neighbor(cell,s);if(n>=0&&tiles[n][0]>=0&&tiles[cell][s]===tiles[n][(s+3)%6])matches++}
    var largest=[0,0,0,0]
    for(var terrain=0;terrain<4;terrain++){
        var seen={}
        for(var start=0;start<tiles.length;start++){
            if(seen[start]||tiles[start].indexOf(terrain)<0)continue
            var queue=[start];seen[start]=true
            for(var p=0;p<queue.length;p++)for(var side=0;side<6;side++){
                var a=queue[p],b=neighbor(a,side)
                if(b>=0&&!seen[b]&&tiles[a][side]===terrain&&tiles[b][(side+3)%6]===terrain){seen[b]=true;queue.push(b)}
            }
            largest[terrain]=Math.max(largest[terrain],queue.length)
        }
    }
    var points=2*matches+(matches===6?12:0),progress=[],completed=0
    for(var g=0;g<goals.length;g++){var goal=goals[g],count=largest[goal.terrain];progress.push(count);if(count>=goal.target){points+=20+5*goal.target;completed++}}
    return {legal:true,points:points,progress:progress,matches:matches,completed:completed}
}
