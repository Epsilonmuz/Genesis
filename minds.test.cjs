const fs=require('node:fs'),assert=require('node:assert/strict'),vm=require('node:vm')
const ctx={module:{}}
vm.runInNewContext(fs.readFileSync('minds.html','utf8').split('<script>')[1].split('</script>')[0],ctx)
const {fresh,evolve,score,shuffled,top}=ctx.module.exports
let solved=0
for(let seed=1;seed<=12;seed++){
 const w=fresh(seed)
 for(let i=0;i<300;i++)evolve(w)
 const p=w.teams[top(w)]
 assert.equal(shuffled(p,0),4)
 for(const a of w.archive)assert.equal(score(a.p,a.rule),16)
 if(score(p,0)===16)solved++
 console.log(seed,score(p,0),w.archive.length)
}
console.log('Solved',solved)
assert(solved>0)
const w=fresh()
for(let i=0;i<250;i++)evolve(w)
w.teach=3
for(let i=0;i<200;i++)evolve(w)
console.log('Preferred convention',w.teams.filter(p=>p.s[0]===3).length)
for(let r=0;r<24;r++){
 const p={s:[0,1,2,3],g:[Array.from({length:16},(_,i)=>ctx.module.exports.target(r,i>>2,i%4))]}
 assert.equal(score(p,r),16);assert.equal(shuffled(p,r),4)
}
