const assert = require('node:assert/strict');
const {simulate, compareStrategies, repeatSimulation} = require('./simulation.js');
const base = {
  seed: 7, dayMinutes: 480, closeMinute: 480,
  technicians: [{id:'e1', skills:['oil','tire'], efficiency:1, lunch:[240,270]}, {id:'m1', skills:['oil','tire','complex'], efficiency:1}],
  bays: [{id:'express', types:['oil','tire']},{id:'main', types:['oil','tire','complex']}],
  equipment: {alignment:1, tire:1}, protectedExpressBays:1,
  jobs: [{id:'long', arrival:0, type:'complex', laborMinutes:120, promised:360}, {id:'quick', arrival:0, type:'oil', laborMinutes:30, promised:90, waiter:true}]
};
const a=simulate(base), b=simulate(base);
assert.deepEqual(a,b,'same seed and configuration is reproducible');
assert.equal(a.jobs.length,2);
assert.ok(a.jobs.every(j=>j.completed || j.carryover));
assert.ok(a.jobs.every(j=>j.events.some(e=>e.stage==='quality-control')),'quality control cannot be skipped');
assert.ok(a.jobs.every(j=>j.events.some(e=>e.stage==='checkout')),'checkout cannot be skipped');
assert.ok(a.metrics.completed>=1);
const occupied = new Map();
for(const j of a.jobs) for(const e of j.events) if(e.stage==='service') for(let t=e.start;t<e.end;t++){const key=e.bay+':'+t;assert.ok(!occupied.has(key),'exclusive bay conflict');occupied.set(key,j.id)}
const quicks=Array.from({length:30},(_,i)=>({id:'q'+i,arrival:i*5,type:'oil',laborMinutes:10,promised:400,waiter:true}));
const starvation=simulate({...base,jobs:[base.jobs[0],...quicks],protectedExpressBays:0,dispatchPolicy:'shortest',starvationMinutes:30});
assert.ok(starvation.jobs.find(j=>j.id==='long').events.some(e=>e.stage==='service'),'long job must progress despite quick jobs');
const comp=compareStrategies(base,['fifo','waiter','shortest','earliest-promise','protected-express','dynamic','hybrid'],3);
assert.equal(comp.length,7);assert.ok(comp.every(c=>c.runs===3 && Number.isFinite(c.mean.completed)));
const reps=repeatSimulation({...base,arrivalRatePerHour:2,demand:[{type:'oil',weight:1,laborMinutes:[20,40]}]},3);
assert.equal(reps.runs.length,3);assert.ok(reps.summary.completed.mean>=0);
console.log('simulation assertions passed');
