extends RefCounted
## Deterministic strategy rules. All persistent state belongs to tribes/person metadata.
## No scene dependency; replay and archive use the same simulation.
const DEFS = {
    "house":{"name":"Lodge","cost":[0,9,2,0],"tech":"","relic":"","time":12.0,"desc":"Adds 3 housing capacity per level."},
    "farm":{"name":"Farm","cost":[0,10,3,0],"tech":"","relic":"","time":16.0,"desc":"Adds renewable berry plots; food gathering +10% per level."},
    "lumber":{"name":"Lumber camp","cost":[0,8,2,0],"tech":"","relic":"","time":12.0,"desc":"Wood gathering +15% per level."},
    "quarry":{"name":"Quarry","cost":[0,8,5,0],"tech":"tools","relic":"","time":16.0,"desc":"Stone and ore gathering +15% per level."},
    "workshop":{"name":"Workshop","cost":[0,14,8,0],"tech":"tools","relic":"","time":20.0,"desc":"Carrying capacity +10% per level."},
    "barracks":{"name":"Guard hall","cost":[0,15,10,0],"tech":"spears","relic":"","time":22.0,"desc":"Tribe combat strength +10% per level."},
    "wisdom":{"name":"Temple of Wisdom","cost":[0,16,12,0],"tech":"","relic":"master","time":24.0,"desc":"Learning plasticity +10% per level; activate a lesson blessing."},
    "ancestors":{"name":"Hall of Ancestors","cost":[0,15,12,0],"tech":"","relic":"family","time":24.0,"desc":"New children inherit a greater share of parental experience; activate a story."},
    "discovery":{"name":"Tower of Discovery","cost":[0,18,14,0],"tech":"","relic":"discover","time":26.0,"desc":"Research rate +15% per level; activate inspiration."},
    "life":{"name":"Fountain of Life","cost":[0,12,15,0],"tech":"","relic":"rescue","time":24.0,"desc":"Rest recovery +10% per level; activate healing."},
    "observatory":{"name":"Celestial Observatory","cost":[0,18,16,2],"tech":"astronomy","relic":"","time":28.0,"desc":"View the next scheduled omen countdown and current season."},
    "gateway":{"name":"Gateway of Worlds","cost":[0,20,15,3],"tech":"","relic":"voyage","time":30.0,"desc":"Produces faith; opens the existing world travel menu."},
}
const MAX_SITES = 24
const ROLES = ["auto","food","wood","stone","builder"]
const GOLD = Color(1.0,0.82,0.45)

static func sites(t: Dictionary) -> Array:
    return t.get("rts_sites",[])

static func levels(t: Dictionary, kind: String) -> int:
    var n := 0
    for s in sites(t):
        if s.kind==kind:
            n+=int(s.level)
    return mini(n,6)

static func cost(kind: String, level: int=1) -> Array:
    var out: Array=[]
    if not DEFS.has(kind):
        return out
    for v in DEFS[kind].cost:
        out.append(int(ceili(float(v)*(1.0+0.6*float(level-1)))))
    return out

static func affordable(t: Dictionary, price: Array) -> bool:
    if price.size()!=4:
        return false
    for i in 4:
        if float(t.stock[i])+0.00001<float(price[i]):
            return false
    return true

static func pay(t: Dictionary, price: Array) -> void:
    for i in 4:
        t.stock[i]=maxf(0.0,float(t.stock[i])-float(price[i]))

static func requirement(t: Dictionary, kind: String, claimed: Dictionary) -> String:
    if not DEFS.has(kind):
        return "Unknown building."
    var def: Dictionary=DEFS[kind]
    if def.tech!="" and not t.tech.has(def.tech):
        return "Requires "+String(def.tech).capitalize()
    if def.relic!="" and not claimed.has(def.relic):
        return "Requires the "+String(def.relic)+" achievement"
    return ""

static func placement(sim,t: Dictionary,x: float,z: float) -> String:
    if not sim.land(x,z) or sim.island_at(x,z)!=int(t.isle_id):
        return "Build on your tribe's island."
    if Vector2(x-float(t.cx),z-float(t.cz)).length()>24.0:
        return "Build within 24 units of your camp."
    if Vector2(x-float(t.cx),z-float(t.cz)).length()<4.5:
        return "Keep the central camp clear."
    for dx in [-1.3,0.0,1.3]:
        for dz in [-1.3,0.0,1.3]:
            if not sim.land(x+dx,z+dz):
                return "The entire foundation needs dry ground."
            if absf(sim.height_at(x+dx,z+dz)-sim.height_at(x,z))>1.5:
                return "Choose flatter ground."
    for i in range(1,13):
        var p:=Vector2(float(t.cx),float(t.cz)).lerp(Vector2(x,z),float(i)/12.0)
        if not sim.land(p.x,p.y):
            return "Choose a site reachable on foot."
    for other in sim.tribes:
        if int(other.id)!=int(t.id) and Vector2(x-float(other.cx),z-float(other.cz)).length()<10.0:
            return "Too close to a rival camp."
        for s in sites(other):
            if Vector2(x-float(s.x),z-float(s.z)).length()<4.5:
                return "Leave space between buildings."
        for h in other.get("hut_pos",[]):
            if Vector2(x-h.x,z-h.y).length()<3.2:
                return "Keep existing homes clear."
    return ""

static func place(sim,kind: String,x: float,z: float,claimed: Dictionary) -> String:
    if sim.chosen<0:
        return "Choose your people."
    var t: Dictionary=sim.tribes[sim.chosen]
    var reason:=requirement(t,kind,claimed)
    if reason!="":
        return reason
    if sites(t).size()>=MAX_SITES:
        return "Building limit reached."
    reason=placement(sim,t,x,z)
    if reason!="":
        return reason
    var price:=cost(kind)
    if not affordable(t,price):
        return "Not enough resources."
    pay(t,price)
    if not t.has("rts_sites"):
        t.rts_sites=[]
    var s: Dictionary={"id":t.rts_sites.size(),"kind":kind,"x":x,"z":z,"level":0,"target":1,"work":0.0,"need":float(DEFS[kind].time),"cooldown":0.0}
    t.rts_sites.append(s)
    sim.log_event("Foundation laid: "+String(DEFS[kind].name),t.id)
    return ""

static func upgrade(sim,t: Dictionary,id: int) -> String:
    if id<0 or id>=sites(t).size() or int(t.id)!=sim.chosen:
        return "Choose one of your buildings."
    var s: Dictionary=sites(t)[id]
    if int(s.level)<1 or int(s.level)>=3 or int(s.level)!=int(s.target):
        return "Finish construction first, or the building is already level 3."
    var target:=int(s.level)+1
    var price:=cost(s.kind,target)
    if not affordable(t,price):
        return "Not enough resources."
    pay(t,price)
    s.target=target
    s.work=0.0
    s.need=float(DEFS[s.kind].time)*(1.0+0.35*float(target-1))
    return ""

static func assign(sim,p,role: String) -> bool:
    if p==null or not p.alive or p.tribe!=sim.chosen or sim.stage(p)<1 or not role in ROLES or p.away>0.0 or p.war>=0 or p.trip>=0:
        return false
    if role=="auto":
        p.remove_meta("rts_role")
    else:
        p.set_meta("rts_role",role)
    p.order.clear()
    p.sequence.clear()
    p.think_t=0.0
    p.target=-1
    return true

static func role_intent(p, current: int) -> int:
    var role:=String(p.get_meta("rts_role","auto"))
    if role=="auto" or not p.order.is_empty() or not p.sequence.is_empty():
        return current
    # Essential self-care is never suppressed by the strategy assignment.
    if p.hunger>=0.62:
        return 4
    if p.energy<=0.25:
        return 5
    if p.carry_a>0.1:
        return 3
    return ["food","wood","stone"].find(role) if role in ["food","wood","stone"] else current

static func build_work(sim,p,dt: float,t: Dictionary) -> bool:
    if String(p.get_meta("rts_role","auto"))!="builder" or p.hunger>=0.62 or p.energy<=0.25 or p.carry_a>0.1 or not p.order.is_empty() or not p.sequence.is_empty():
        return false
    var best: Dictionary={}
    var distance:=1e9
    for s in sites(t):
        if int(s.level)>=int(s.target) or not sim.land(s.x,s.z):
            continue
        if sim.island_at(p.x,p.z)!=sim.island_at(s.x,s.z):
            continue
        var d:=Vector2(p.x-float(s.x),p.z-float(s.z)).length()
        if d<distance:
            distance=d
            best=s
    if best.is_empty():
        return false
    p.intent=1
    p.target=-1
    p.think_t=0.0
    if distance>1.6:
        sim._walk(p,best.x,best.z,dt)
        p.energy=maxf(0.0,p.energy-0.004*dt)
    else:
        p.working=true
        p.energy=maxf(0.0,p.energy-0.003*dt)
        best.work=minf(float(best.need),float(best.work)+dt*(0.65+0.5*float(p.skills[1])))
        if float(best.work)>=float(best.need):
            finish(sim,t,best,p)
    return true

static func finish(sim,t: Dictionary,s: Dictionary,p) -> void:
    if int(s.level)>=int(s.target):
        return
    s.level=s.target
    var name: String=DEFS[s.kind].name
    if s.kind=="farm":
        for offset in [Vector2(-1,0),Vector2(1,0),Vector2(0,1)]:
            var x: float=s.x+offset.x
            var z: float=s.z+offset.y
            if sim.land(x,z):
                sim.add_node(0,x,z,4.0,0.04)
    p.reward+=0.5
    sim.mile(p,"rts_"+str(s.id)+"_"+str(s.level),"Built "+name)
    sim.log_event(name+" reached level "+str(s.level),t.id)
    sim.chron("building",name+" completed",s.x,s.z,t.id)
    sim.cue("hut",s.x,s.z)
    sim.huts_dirty=true

static func gather_bonus(t: Dictionary,kind: int) -> float:
    match kind:
        0,4: return 1.0+0.10*levels(t,"farm")
        1: return 1.0+0.15*levels(t,"lumber")
        2,3: return 1.0+0.15*levels(t,"quarry")
    return 1.0

static func activate(sim,t: Dictionary,id: int) -> String:
    if sim.chosen!=int(t.id) or id<0 or id>=sites(t).size():
        return "Choose your building."
    var s: Dictionary=sites(t)[id]
    if int(s.level)<1:
        return "Finish construction."
    if sim.time<float(s.cooldown):
        return "Power recharging."
    if not s.kind in ["wisdom","ancestors","discovery","life"]:
        return "This building provides a passive benefit."
    if sim.faith<5.0:
        return "Requires 5 faith."
    var pop: Array=sim.alive_in(t.id)
    var used:=0
    if s.kind=="wisdom":
        for p in pop:
            if used>=int(s.level)*3:
                break
            if sim.stage(p)>=1 and p.brain.short_term()>0.001:
                p.brain.sleep(1.0+float(s.level))
                used+=1
    elif s.kind=="ancestors":
        var elder=null
        for p in pop:
            if sim.stage(p)==4:
                elder=p
                break
        if elder!=null:
            for p in pop:
                if sim.stage(p)<3 and p!=elder and used<int(s.level)*3:
                    p.brain.hear(elder.brain,0.05*float(s.level))
                    used+=1
    elif s.kind=="discovery":
        t.insp=minf(float(t.insp)+float(s.level)*5.0,sim.idea_cost(t)*1.5)
        used=1
    elif s.kind=="life":
        for p in pop:
            if used>=int(s.level)*2:
                break
            if p.hp<0.95 or p.fear>0.1:
                p.hp=minf(1.0,p.hp+0.25)
                p.fear=maxf(0.0,p.fear-0.5)
                used+=1
    if used==0:
        return "No eligible beneficiary yet."
    sim.faith-=5.0
    s.cooldown=sim.time+60.0
    sim.cue("bless",s.x,s.z)
    return ""
