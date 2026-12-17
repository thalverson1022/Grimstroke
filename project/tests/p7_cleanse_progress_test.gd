extends "res://tests/p7_m2_t3b_ui_test.gd"
func run() -> void:
	var attack:=load("res://data/skills/quick_cut.tres").duplicate(true) as Skill
	attack.base_execution_ms=100
	attack.min_execution_ms=100
	var buff:=Skill.new()
	buff.id="test.cleanse_buff"
	buff.category=Skill.Category.SELF_BUFF
	buff.base_execution_ms=100
	buff.min_execution_ms=100
	var hold:=load("res://data/skills/hold.tres").duplicate(true) as Skill
	hold.base_execution_ms=100
	hold.min_execution_ms=100
	var enemy:=Monster.new()
	enemy.hp=1000000
	enemy.cleanse_threshold=3
	var rotation: Array[Skill]=[attack,buff,attack,hold,attack]
	var result:=CombatResolver.resolve(rotation,PlayerStats.new(),enemy,1000,1234)
	check(result.is_valid and result.cast_events.size()>=5,"real resolver produces attacks with interleaved non-counting casts")
	var counters: Array[int]=[]
	var presenter:=CombatPlaybackPresenter.new()
	root.add_child(presenter)
	presenter.cleanse_progress_changed.connect(func(value,threshold):counters.append(value);check(threshold==3,"actual threshold forwarded"))
	presenter.start(result,enemy,false,false,false)
	presenter.advance(0.2)
	check(counters==[0,1],"buff does not erase first hit progress")
	presenter.advance(0.3)
	check(counters==[0,1,2,0],"hold preserves counter and threshold hit resets it")
	presenter.skip()
	var normal: Array[int]=counters.duplicate()
	counters.clear()
	presenter.start(result,enemy,false,false,false)
	presenter.skip()
	check(counters==normal,"normal plus skip and full skip consume same recorded progress")
	var denied:=PlayerStats.new()
	denied.special_effects["enemy_denial"]={"cleanse":true}
	var blocked:=CombatResolver.resolve(rotation,denied,enemy,1000,1234)
	counters.clear()
	presenter.start(blocked,enemy,false,false,false)
	presenter.skip()
	check(counters==[0],"cleanse denial does not invent progress")
	var combat=load("res://scenes/combat/combat_screen.tscn").instantiate()
	root.add_child(combat)
	await settle()
	combat._map_overlay.hide()
	combat._story_overlay.hide()
	combat._tavern_arrival.hide()
	combat._enemy_hud.show()
	combat._playback_active=true
	combat._set_enemy_hud_display("Cleanse progress target",enemy.hp,enemy.hp,enemy.armor,enemy.poison_resistance)
	combat._refresh_enemy_effect_chips(enemy)
	var chip: Control
	for child in combat._hud_control_row.get_children():
		if child.get_meta("effect_id","")=="cleanse_threshold": chip=child
	check(chip!=null and chip.get_node("Text").text=="0/3","mounted initial Cleanse label is zero over threshold")
	presenter.cleanse_progress_changed.connect(combat._set_cleanse_progress)
	presenter.start(result,enemy,false,false,false)
	presenter.advance(0.3)
	check(chip.get_node("Text").text=="2/3","real recorded events update mounted Cleanse label")
	combat._refresh_enemy_hud()
	check(chip.get_node("Text").text=="2/3","ordinary HUD refresh cannot reset active playback progress")
	for dimensions in [Vector2i(1280,720),Vector2i(960,540)]:
		await size_to(dimensions)
		await shot("cleanse_progress_"+str(dimensions.x))
	presenter.advance(0.2)
	check(chip.get_node("Text").text=="0/3","recorded cleanse resets mounted label immediately")
	combat._playback_active=false
	presenter.queue_free()
	print("Cleanse progress: ","FAIL" if failed else "PASS"," (",checks," checks)")
	quit(1 if failed else 0)
