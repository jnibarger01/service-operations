const assert=require('node:assert/strict');const I=require('./integration.js');
const rows=I.parse('RO,service,hours,promise\n123,"Oil, filter",0.8,2026-12-05T12:00\n','csv',{id:'RO',services:'service'});
assert.equal(rows[0].services,'Oil, filter');assert.equal(rows[0].hours,.8);
assert.equal(I.preview([{id:'123'}],rows).duplicates.length,1);
assert.throws(()=>I.parse('[{"id":"1"},{"id":"1"}]'),/Duplicate/);
assert.throws(()=>I.parse('[{"id":"1","promise":"tomorrow"}]'),/promised/);
assert.equal(I.parse(I.exportCsv(rows),'csv')[0].id,'123');
console.log('Integration tests passed');
