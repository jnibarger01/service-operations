(function(root){
  'use strict';
  function cloudWorkspace(client, workspaceId, {onChange=()=>{}, onStatus=()=>{}}={}) {
    if(!client || !workspaceId) throw new Error('Authenticated client and workspace ID required');
    let channel, dirty = new Map(), inFlight = new Set(), online = true;
    const key = (id)=>String(id);
    async function identity(){
      const {data,error}=await client.auth.getUser();
      if(error || !data?.user) throw new Error('Authentication required');
      return data.user;
    }
    async function load(){
      await identity();
      const {data,error}=await client.from('so_repair_orders').select('*').eq('workspace_id',workspaceId);
      if(error) throw error;
      return data;
    }
    async function save(record, payload){
      await identity();
      if(!record?.id || !Number.isSafeInteger(record.version) || record.version<0) throw new Error('Versioned record required');
      if(record.workspace_id!==workspaceId) throw new Error('Workspace mismatch');
      const id=key(record.id);
      if(inFlight.has(id)) throw new Error('Save already in progress for this record');
      inFlight.add(id);
      dirty.set(id,{record,payload});
      try {
        const {data,error}=await client.rpc('so_update_ro',{
          p_workspace:workspaceId,p_id:record.id,p_expected_version:record.version,p_payload:payload
        });
        if(error){
          if(error.code==='40001') {
            const conflict=new Error('Concurrent edit conflict; review server version before retrying');
            conflict.code='CONFLICT'; conflict.local={record,payload};
            throw conflict;
          }
          throw error;
        }
        dirty.delete(id); online=true; onStatus('saved');
        return data;
      } catch(error){
        online=false; onStatus(error.code==='CONFLICT'?'conflict':'offline');
        throw error;
      } finally {
        inFlight.delete(id);
      }
    }
    function subscribe(){
      if(channel) return channel;
      channel=client.channel('so-ro-'+workspaceId)
        .on('postgres_changes',{event:'*',schema:'public',table:'so_repair_orders',filter:'workspace_id=eq.'+workspaceId},
          (event)=>{if(!dirty.has(key(event.new?.id || event.old?.id))) onChange(event); else onStatus('conflict');})
        .subscribe((status)=>{online=status==='SUBSCRIBED';onStatus(online?'connected':'reconnecting');});
      return channel;
    }
    async function reconnect(){
      const records=await load();
      online=true;onStatus('connected');
      return {records,pending:[...dirty.values()]};
    }
    async function stop(){if(channel){await client.removeChannel(channel);channel=null;}}
    return {load,save,subscribe,reconnect,stop,pending:()=>[...dirty.values()],isOnline:()=>online};
  }
  const api={cloudWorkspace};
  if(typeof module!=='undefined') module.exports=api; else root.ServiceCloudV11=api;
})(globalThis);
