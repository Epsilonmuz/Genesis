import assert from 'node:assert/strict'
import {record} from './fish-milestones.mjs'
const e={id:'world/1/3',g:1,t:24,kind:'catch',count:1}
const initial=Object.freeze([])
const a=record(initial,e)
assert.equal(a.added.length,1)
assert.equal(initial.length,0)
assert.equal(record(a.ledger,e).added.length,0)
assert.equal(record(a.ledger,{...e,count:4}).added.length,0)
const b=record(a.ledger,{...e,count:15})
assert.equal(b.added.length,2)
assert.equal(record(JSON.parse(JSON.stringify(b.ledger)),{...e,count:16}).added.length,0)
assert.equal(record(b.ledger,{...e,id:'world/1/4'}).added.length,1)
assert.equal(record(b.ledger,{...e,t:600,kind:'offspring',count:5}).added.length,2)
assert.equal(record([],{...e,count:0}).added.length,0)
assert.throws(()=>record([],{...e,count:-1}))
// the page inlines the observer (so it opens straight from a file): it must stay identical to the module
import {readFileSync} from 'node:fs'
const src=f=>readFileSync(new URL('./'+f,import.meta.url),'utf8'),body=(x,start)=>{let i=x.indexOf(start),j=x.indexOf('{',i);return x.slice(j,x.indexOf('\n}',j)+2)}
assert.equal(body(src('index.html'),'function msRecord('),body(src('fish-milestones.mjs'),'export function record('),'index.html msRecord matches fish-milestones.mjs')
console.log('Fish milestone checks passed (module and the copy inlined in index.html)')
