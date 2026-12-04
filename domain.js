(function(root){
  const D={
    minutes(value){if(typeof value==='number')return value;const n=Date.parse(value);return Number.isFinite(n)?Math.floor(n/60000):NaN},
    duration(job){return Math.max(1,Number(job.elapsedMinutes ?? ((Number(job.laborHours||0)*60/Math.max(.1,Number(job.efficiency||1)))||30)))},
    qualified(tech,job){const required=[...(job.skills||[]),...(job.certifications||[])];if(job.recallCode)required.push('recall:'+job.recallCode);return required.every(s=>(tech.skills||[]).includes(s)||(tech.certifications||[]).includes(s))&&(!job.lane||job.lane!=='Quick'||tech.expressEligible!==false)&&(!job.lane||job.lane!=='Main'||tech.mainEligible!==false)},
    overlap(a,b){return a.start<b.end&&b.start<a.end},
    free(resource,start,end){return !(resource.busy||[]).some(x=>D.overlap({start,end},x))},
    available(tech,start,end){return (tech.shifts||[]).some(s=>start>=s.start&&end<=s.end)&&!(tech.breaks||[]).some(s=>D.overlap({start,end},s))&&!(tech.absences||[]).some(s=>D.overlap({start,end},s))&&D.free(tech,start,end)},
    productiveMinutes(tech,start,end){let total=0;for(const shift of tech.shifts||[]){let a=Math.max(start,shift.start),b=Math.min(end,shift.end);if(a>=b)continue;let blocked=[...(tech.breaks||[]),...(tech.absences||[])];let points=[a,b,...blocked.flatMap(x=>[Math.max(a,Math.min(b,x.start)),Math.max(a,Math.min(b,x.end))])].sort((x,y)=>x-y);for(let i=0;i<points.length-1;i++){const m=(points[i]+points[i+1])/2;if(!blocked.some(x=>x.start<=m&&m<x.end))total+=points[i+1]-points[i]}}return total},
    remainingMinutes(tech,start,end){let cap=D.productiveMinutes(tech,start,end),assigned=(tech.busy||[]).reduce((n,x)=>n+Math.max(0,Math.min(end,x.end)-Math.max(start,x.start)),0);return Math.max(0,cap-assigned)}
  };if(typeof module!=='undefined')module.exports=D;else root.ServiceDomain=D;
})(globalThis);
