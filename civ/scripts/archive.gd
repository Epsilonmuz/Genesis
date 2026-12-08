extends RefCounted

const Sim = preload("res://scripts/sim.gd")
const PATH = "user://genesis-island-v1.bin"
const LIMIT = 33554432

static func fields(obj, skip := []) -> Dictionary:
    var result := {}
    for prop in obj.get_property_list():
        if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not prop.name in skip:
            result[prop.name] = obj.get(prop.name)
    result["_metadata"]={}
    for k in obj.get_meta_list():
        result["_metadata"][k]=obj.get_meta(k)
    return result

static func apply(obj, data):
    for k in data.get("_metadata",{}):
        obj.set_meta(k,data["_metadata"][k])
    for prop in obj.get_property_list():
        if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and data.has(prop.name):
            obj.set(prop.name,data[prop.name])

static func capture(sim) -> PackedByteArray:
    var people := []
    for p in sim.people:
        people.append([fields(p,["brain"]),fields(p.brain)])
    var raw := var_to_bytes([1,fields(sim,["people","rng","word_lab"]),people,sim.rng.seed,sim.rng.state,fields(sim.word_lab)])
    if raw.size()>LIMIT:
        return PackedByteArray()
    return raw.compress(FileAccess.COMPRESSION_DEFLATE)

static func restore(blob: PackedByteArray):
    if blob.is_empty():
        return null
    var raw := blob.decompress_dynamic(LIMIT,FileAccess.COMPRESSION_DEFLATE)
    var data = bytes_to_var(raw)
    if not data is Array or data.size()!=6 or data[0]!=1 or not data[1].has("tribes"):
        return null
    var sim = Sim.new()
    apply(sim,data[1])
    for pair in data[2]:
        var p = Sim.Person.new()
        apply(p,pair[0])
        p.brain = Sim.Brain.new()
        apply(p.brain,pair[1])
        sim.people.append(p)
    sim.rng.seed=data[3]
    sim.rng.state=data[4]
    apply(sim.word_lab,data[5])
    sim.nodes_dirty=true
    sim.huts_dirty=true
    return sim

static func save(sim,path=PATH) -> bool:
    var blob = capture(sim)
    if blob.is_empty():
        return false
    var tmp = path+".tmp"
    var file = FileAccess.open(tmp,FileAccess.WRITE)
    if file==null:
        return false
    file.store_buffer(blob)
    file.flush()
    var ok = file.get_error()==OK
    file.close()
    if not ok or FileAccess.get_file_as_bytes(tmp)!=blob:
        return false
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path))==OK

static func load_slot(path=PATH):
    if not FileAccess.file_exists(path):
        return null
    return restore(FileAccess.get_file_as_bytes(path))

var host
var list := OptionButton.new()
var status := Label.new()
var timeline := []
var due := 0.0

func sample():
    if host.sim.time<due or host.get_tree().has_meta("present"):
        return
    due=host.sim.time+30
    var blob=capture(host.sim)
    if blob.is_empty():
        return
    timeline.append([host.sim.time,blob])
    var total=0
    for item in timeline:
        total+=item[1].size()
    while timeline.size()>12 or (total>16777216 and timeline.size()>1):
        total-=timeline.pop_front()[1].size()
    refresh()

func refresh():
    var selected=list.get_item_id(list.selected) if list.selected>=0 else -1
    list.clear()
    for item in timeline:
        list.add_item("Island at %.1f s" % item[0],int(item[0]*10))
    if list.item_count:
        list.select(list.get_item_index(selected) if list.get_item_index(selected)>=0 else list.item_count-1)

func switch_to(sim, visiting):
    if sim==null:
        status.text="No readable island found."
        return
    var tree=host.get_tree()
    tree.set_meta("arrival",sim)
    tree.set_meta("timeline",timeline if visiting or tree.has_meta("returning") else [])
    tree.call_deferred("reload_current_scene")

func visit():
    if list.selected<0 or host.get_tree().has_meta("present"):
        return
    var old=capture(host.sim)
    if old.is_empty():
        status.text="Island too large to protect the present."
        return
    var past=restore(timeline[list.selected][1])
    if past!=null:
        host.get_tree().set_meta("present",old)
        switch_to(past,true)

func back():
    var tree=host.get_tree()
    if tree.has_meta("present"):
        var live=restore(tree.get_meta("present"))
        if live!=null:
            tree.remove_meta("present")
            tree.set_meta("returning",true)
            switch_to(live,false)

func build(parent):
    var row=HFlowContainer.new()
    parent.add_child(row)
    if host.get_tree().has_meta("present"):
        row.add_child(host._button("Return to present",back))
        status.text="Historical visit. Changes here are temporary."
    else:
        row.add_child(host._button("Save island",func(): status.text="Saved locally." if save(host.sim) else "Save failed."))
        row.add_child(host._button("Load island",confirm_load))
        row.add_child(list)
        row.add_child(host._button("Visit in 3D",visit))
        refresh()
    status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    parent.add_child(status)

func confirm_load():
    var dialog=ConfirmationDialog.new()
    dialog.dialog_text="Replace this session with the saved island? Unsaved progress and the checkpoint list will be lost."
    host.add_child(dialog)
    dialog.confirmed.connect(func(): switch_to(load_slot(),false))
    dialog.visibility_changed.connect(func():
        if not dialog.visible:
            dialog.queue_free())
    dialog.popup_centered()

var dialog_panel
func open():
    if dialog_panel==null:
        dialog_panel=AcceptDialog.new()
        dialog_panel.title="Island archive"
        dialog_panel.ok_button_text="Close"
        host.add_child(dialog_panel)
        var box=VBoxContainer.new()
        box.custom_minimum_size.x=300
        dialog_panel.add_child(box)
        build(box)
    dialog_panel.popup_centered()

func _notification(what):
    if what==NOTIFICATION_PREDELETE:
        for node in [list,status]:
            if is_instance_valid(node) and not node.is_inside_tree() and node.get_parent()==null:
                node.free()
