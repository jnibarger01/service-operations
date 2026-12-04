const assert=require('node:assert/strict');
const {test}=require('node:test');
const {cloudWorkspace}=require('./cloud-v11.js');
const workspace='11111111-1111-4111-8111-111111111111';
const record={id:'22222222-2222-4222-8222-222222222222',workspace_id:workspace,version:1};
function mock(result={data:{...record,version:2}}){
  const calls=[];
  const client={auth:{getUser:async()=>({data:{user:{id:'user'}}})},
    from:(table)=>({select:(columns)=>({eq:async(field,value)=>{calls.push({table,columns,field,value});return {data:[record]};}})}),
    rpc:async(name,args)=>{calls.push({name,args});return result;},
    channel:()=>({on(){return this},subscribe(){return this}}),removeChannel:async()=>{}};
  return {client,calls};
}
test('requires authenticated user and tenant-matched versioned record',async()=>{
  const {client,calls}=mock(); const w=cloudWorkspace(client,workspace);
  await assert.rejects(w.save({...record,workspace_id:'other'},{}),/Workspace mismatch/);
  assert.equal(calls.length,0);
  client.auth.getUser=async()=>({data:{user:null}});
  await assert.rejects(w.load(),/Authentication required/);
});
test('loads only requested workspace and writes using expected version',async()=>{
  const {client,calls}=mock();const w=cloudWorkspace(client,workspace);
  assert.deepEqual(await w.load(),[record]);
  assert.equal((await w.save(record,{status:'ready'})).version,2);
  assert.equal(w.pending().length,0);
  assert.equal(calls[0].value,workspace);
  assert.equal(calls[1].args.p_expected_version,1);
});
test('conflict retains unsaved edit for explicit resolution',async()=>{
  const {client}=mock({error:{code:'40001'}});const w=cloudWorkspace(client,workspace);
  await assert.rejects(w.save(record,{status:'updated'}),{code:'CONFLICT'});
  assert.equal(w.pending().length,1);
});
test('connectivity error retains edit across reconnect',async()=>{
  const {client}=mock({error:{code:'NETWORK'}});const w=cloudWorkspace(client,workspace);
  await assert.rejects(w.save(record,{status:'updated'}));
  assert.equal(w.isOnline(),false);
  const state=await w.reconnect();
  assert.equal(state.pending.length,1);
  assert.equal(state.records.length,1);
});
test('parallel saves cannot drop a newer pending edit',async()=>{
  const {client}=mock(); let finish;
  client.rpc=()=>new Promise(resolve=>{finish=()=>resolve({data:{...record,version:2}})});
  const w=cloudWorkspace(client,workspace);
  const first=w.save(record,{status:'one'});
  await new Promise(resolve=>setImmediate(resolve));
  await assert.rejects(w.save(record,{status:'two'}),/already in progress/);
  finish();await first;
});
