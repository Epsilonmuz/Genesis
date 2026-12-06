// Pure observer. Call after a live catch, or after selecting parents.
// Persist the returned ledger with the world. No random draws or fitness changes.
export function record(ledger,event){
 const {id,g,t,kind,count}=event
 if(typeof id!=='string'||!id.trim()||![g,t,count].every(Number.isSafeInteger)||g<1||t<0||t>600||count<0)throw Error('Invalid milestone evidence')
 const rules=kind==='catch'?[[1,'First light'],[5,'Forager'],[15,'Gold collector']]:kind==='offspring'?[[1,'First descendant'],[5,'Family founder']]:null
 if(!rules)throw Error('Unknown event')
 const added=rules.filter(([threshold,title])=>count>=threshold&&!ledger.some(x=>x.id===id&&x.title===title)).map(([threshold,title])=>({id,g,t,kind,count,threshold,title}))
 return {ledger:ledger.concat(added),added}
}
