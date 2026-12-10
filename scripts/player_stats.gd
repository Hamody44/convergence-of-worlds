class_name PlayerStats
extends Resource

## Shared progression foundation for all four Ascension paths.
signal path_selected(path: Path)
signal stat_changed(stat_name: String, new_value: int)
signal soul_points_changed(new_value: int)
signal skill_changed(skill_id: String, unlocked: bool)
signal progression_changed
signal experience_changed(current: int, maximum: int)
signal level_up(new_level: int)
signal ascension_changed(rank: int, progress: float)
signal breakthrough_completed(new_rank: int)
signal save_reset
signal equipment_changed
signal quest_updated(quest_id: String)
signal quest_completed(quest_id: String)

enum Path {
	NONE,
	MARTIAL_ARTS,
	CULTIVATION,
	MAGIC,
	KNIGHTHOOD
}

const SAVE_PATH := "user://save_data.json"
const MAX_ASCENSION_RANK: int = 9

@export_category("Identity")
@export var chosen_path: Path = Path.NONE
@export var level: int = 1
@export var experience: int = 0
@export var experience_to_next_level: int = 100
@export var soul_points: int = 0
@export var current_stage: int = 1
@export var equipped_weapon: Dictionary = {}
@export var equipped_armor: Dictionary = {}
@export var inventory: Array[Dictionary] = []
@export var quest_progress: Dictionary = {}
@export var completed_quests: Array[String] = []

@export_category("Ascension")
@export var ascension_rank: int = 1
@export var ascension_progress: float = 0.0

@export_category("Soul Tree")
@export var strength: int = 1
@export var wisdom: int = 1
@export var agility: int = 1
@export var speed: int = 1
@export var willpower: int = 1

@export_category("Martial Arts")
@export var body_soul_will_sync: float = 0.0
@export var martial_rank: int = 0

@export_category("Cultivation")
@export var qi: float = 0.0
@export var cultivation_realm: int = 0
@export var soul_grade: int = 0

@export_category("Magic")
@export var magic_circles: int = 0
@export var mana: float = 0.0
@export var maximum_mana: float = 25.0

@export_category("Knighthood")
@export var sword_skill: float = 0.0
@export var aura: float = 0.0
@export var knight_rank: int = 0

const BASE_MOVE_SPEED: float = 5.0
const SPEED_PER_POINT: float = 0.35

var unlocked_skills: Dictionary = {}
var is_loading: bool = false

func get_move_speed() -> float:
	return BASE_MOVE_SPEED + float(maxi(speed - 1, 0)) * SPEED_PER_POINT

func get_damage_multiplier() -> float:
	return 1.0 + float(maxi(ascension_rank - 1, 0)) * 0.25

func get_energy_multiplier() -> float:
	return get_damage_multiplier()

func get_effective_stat(stat_name: String) -> float:
	var stat_value := 0.0
	var base_stat_names := [
		"strength", "wisdom", "agility", "speed", "willpower",
		"health", "mana", "qi", "aura", "sword_skill"
	]
	if stat_name in base_stat_names:
		var base_value: Variant = get(stat_name)
		if typeof(base_value) == TYPE_INT or typeof(base_value) == TYPE_FLOAT:
			stat_value = float(base_value)
	for equipment: Dictionary in [equipped_weapon, equipped_armor]:
		var bonuses: Variant = equipment.get("stats", {})
		if bonuses is Dictionary:
			var bonus: Variant = bonuses.get(stat_name, 0.0)
			if typeof(bonus) == TYPE_INT or typeof(bonus) == TYPE_FLOAT:
				stat_value += float(bonus)
	return stat_value

func get_level_title(arabic: bool = false) -> String:
	var index := clampi((level - 1) / 5, 0, 5)
	var english := ["Novice", "Awakened", "Pathfinder", "Ascendant", "Champion", "World Walker"]
	var arabic_names := ["مبتدئ", "مستيقظ", "مكتشف المسار", "صاعد", "بطل", "جوّال العوالم"]
	return String((arabic_names if arabic else english)[index])

func choose_path(new_path: Path) -> bool:
	if chosen_path != Path.NONE or new_path == Path.NONE:
		return false
	chosen_path = new_path
	soul_points = 3
	path_selected.emit(chosen_path)
	soul_points_changed.emit(soul_points)
	experience_changed.emit(experience, experience_to_next_level)
	save_to_disk()
	return true

func add_experience(amount: int) -> void:
	if amount <= 0:
		return
	experience += amount
	var did_level_up := false
	while experience >= experience_to_next_level:
		experience -= experience_to_next_level
		level += 1
		soul_points += 2
		experience_to_next_level = 100 + (level - 1) * 35
		did_level_up = true
	soul_points_changed.emit(soul_points)
	experience_changed.emit(experience, experience_to_next_level)
	if did_level_up:
		level_up.emit(level)
	save_to_disk()

func add_test_soul_point() -> void:
	soul_points += 1
	soul_points_changed.emit(soul_points)
	save_to_disk()

func get_quest_definitions() -> Array[Dictionary]:
	return [
		{"id": "first_hunt", "title": "First Hunt", "title_ar": "الصيد الأول", "description": "Defeat 3 Void Hunters.", "description_ar": "اهزم 3 من صيادي الفراغ.", "target": 3, "reward_xp": 100, "reward_soul": 1, "path": Path.NONE, "requires": [], "story": false},
		{"id": "treasure_seeker", "title": "Treasure Seeker", "title_ar": "باحث الكنوز", "description": "Open 2 loot chests.", "description_ar": "افتح صندوقي غنائم.", "target": 2, "reward_xp": 130, "reward_soul": 1, "path": Path.NONE, "requires": [], "story": false},
		{"id": "boss_slayer", "title": "Boss Slayer", "title_ar": "صائد الزعماء", "description": "Defeat an area boss.", "description_ar": "اهزم زعيم منطقة.", "target": 1, "reward_xp": 250, "reward_soul": 2, "path": Path.NONE, "requires": [], "story": false},
		{"id": "world_walker", "title": "World Walker", "title_ar": "جوّال العوالم", "description": "Reach Stage 3.", "description_ar": "صل إلى المرحلة الثالثة.", "target": 3, "reward_xp": 300, "reward_soul": 3, "path": Path.NONE, "requires": [], "story": false},
		{"id": "martial_trial", "title": "The Empty-Handed Trial", "title_ar": "اختبار اليد الخالية", "description": "Defeat 5 enemies through discipline.", "description_ar": "اهزم 5 أعداء بانضباط المقاتل.", "target": 5, "reward_xp": 180, "reward_soul": 1, "path": Path.MARTIAL_ARTS, "requires": ["first_hunt"], "story": true},
		{"id": "martial_oath", "title": "Oath of the Unbroken", "title_ar": "عهد الذي لا ينكسر", "description": "Use your path skills 3 times.", "description_ar": "استخدم مهارات مسارك 3 مرات.", "target": 3, "reward_xp": 260, "reward_soul": 2, "path": Path.MARTIAL_ARTS, "requires": ["martial_trial"], "story": true},
		{"id": "cultivation_trial", "title": "Echoes of the Meridian", "title_ar": "أصداء المسار الروحي", "description": "Open 3 ancient loot chests.", "description_ar": "افتح 3 صناديق غنائم قديمة.", "target": 3, "reward_xp": 180, "reward_soul": 1, "path": Path.CULTIVATION, "requires": ["treasure_seeker"], "story": true},
		{"id": "cultivation_awakening", "title": "The Quiet Awakening", "title_ar": "الصحوة الهادئة", "description": "Use your path skills 3 times.", "description_ar": "استخدم مهارات مسارك 3 مرات.", "target": 3, "reward_xp": 280, "reward_soul": 2, "path": Path.CULTIVATION, "requires": ["cultivation_trial"], "story": true},
		{"id": "magic_echoes", "title": "The Unwritten Grimoire", "title_ar": "المخطوطة غير المكتوبة", "description": "Defeat an area boss with arcane power.", "description_ar": "اهزم زعيم منطقة بقوة السحر.", "target": 1, "reward_xp": 220, "reward_soul": 1, "path": Path.MAGIC, "requires": ["boss_slayer"], "story": true},
		{"id": "magic_grimoire", "title": "Voice Beyond the Circle", "title_ar": "صوت ما وراء الدائرة", "description": "Use your path skills 3 times.", "description_ar": "استخدم مهارات مسارك 3 مرات.", "target": 3, "reward_xp": 300, "reward_soul": 2, "path": Path.MAGIC, "requires": ["magic_echoes"], "story": true},
		{"id": "knight_vigil", "title": "The Knight's Vigil", "title_ar": "حراسة الفارس", "description": "Defeat 5 enemies while protecting the arena.", "description_ar": "اهزم 5 أعداء وأنت تحمي الساحة.", "target": 5, "reward_xp": 180, "reward_soul": 1, "path": Path.KNIGHTHOOD, "requires": ["first_hunt"], "story": true},
		{"id": "knight_legend", "title": "Banner at the Summit", "title_ar": "راية القمة", "description": "Use your path skills 3 times to raise the banner.", "description_ar": "استخدم مهارات مسارك 3 مرات لرفع الراية.", "target": 3, "reward_xp": 320, "reward_soul": 2, "path": Path.KNIGHTHOOD, "requires": ["knight_vigil"], "story": true}
	]

func get_quest_definition(quest_id: String) -> Dictionary:
	for definition: Dictionary in get_quest_definitions():
		if String(definition.get("id", "")) == quest_id:
			return definition
	return {}

func get_quest_progress(quest_id: String) -> int:
	return int(quest_progress.get(quest_id, 0))

func is_quest_available(quest_id: String) -> bool:
	var definition := get_quest_definition(quest_id)
	if definition.is_empty():
		return false
	var quest_path := int(definition.get("path", Path.NONE))
	if quest_path != int(Path.NONE) and quest_path != int(chosen_path):
		return false
	for prerequisite in definition.get("requires", []):
		if not is_quest_completed(String(prerequisite)):
			return false
	return true

func is_quest_completed(quest_id: String) -> bool:
	return quest_id in completed_quests

func advance_quest(quest_id: String, amount: int = 1) -> void:
	var definition := get_quest_definition(quest_id)
	if definition.is_empty() or is_quest_completed(quest_id) or not is_quest_available(quest_id) or amount <= 0:
		return
	var target := int(definition.get("target", 1))
	var new_value := mini(get_quest_progress(quest_id) + amount, target)
	quest_progress[quest_id] = new_value
	quest_updated.emit(quest_id)
	if new_value >= target:
		completed_quests.append(quest_id)
		add_experience(int(definition.get("reward_xp", 0)))
		soul_points += int(definition.get("reward_soul", 0))
		soul_points_changed.emit(soul_points)
		quest_completed.emit(quest_id)
	save_to_disk()

func set_stage(stage_number: int) -> void:
	current_stage = maxi(stage_number, 1)
	save_to_disk()
	progression_changed.emit()

func add_gear(item: Dictionary) -> void:
	inventory.append(item.duplicate(true))
	equipment_changed.emit()
	save_to_disk()

func equip_gear(index: int) -> bool:
	if index < 0 or index >= inventory.size(): return false
	var item: Dictionary = inventory[index]
	if String(item.get("slot", "")) == "Weapon": equipped_weapon = item.duplicate(true)
	else: equipped_armor = item.duplicate(true)
	inventory.remove_at(index)
	equipment_changed.emit()
	save_to_disk()
	return true

func salvage_gear(index: int) -> bool:
	if index < 0 or index >= inventory.size(): return false
	if String(inventory[index].get("rarity", "Common")) == "Ascendant": soul_points += 1
	experience += int(inventory[index].get("power", 1)) * 4
	inventory.remove_at(index)
	experience_changed.emit(experience, experience_to_next_level)
	soul_points_changed.emit(soul_points)
	equipment_changed.emit()
	save_to_disk()
	return true

func spend_soul_point(stat_name: String) -> bool:
	if soul_points <= 0:
		return false
	if not stat_name in ["strength", "wisdom", "agility", "speed", "willpower"]:
		return false
	set(stat_name, int(get(stat_name)) + 1)
	soul_points -= 1
	stat_changed.emit(stat_name, int(get(stat_name)))
	soul_points_changed.emit(soul_points)
	save_to_disk()
	return true

func unlock_skill(skill_id: String) -> bool:
	var definition: Dictionary = get_skill_definition(skill_id)
	if definition.is_empty() or is_skill_unlocked(skill_id):
		return false
	for prerequisite in definition.get("requires", []):
		if not is_skill_unlocked(String(prerequisite)):
			return false
	var cost: int = int(definition.get("cost", 1))
	if soul_points < cost:
		return false
	soul_points -= cost
	unlocked_skills[skill_id] = true
	skill_changed.emit(skill_id, true)
	soul_points_changed.emit(soul_points)
	save_to_disk()
	return true

func is_skill_unlocked(skill_id: String) -> bool:
	return bool(unlocked_skills.get(skill_id, false))

func can_unlock_skill(skill_id: String) -> bool:
	var definition := get_skill_definition(skill_id)
	if definition.is_empty() or is_skill_unlocked(skill_id) or soul_points < int(definition.get("cost", 1)):
		return false
	for prerequisite in definition.get("requires", []):
		if not is_skill_unlocked(String(prerequisite)):
			return false
	return true

func can_breakthrough() -> bool:
	return chosen_path != Path.NONE and ascension_rank < MAX_ASCENSION_RANK and ascension_progress >= 100.0

func advance_path_progress(amount: float) -> void:
	if chosen_path == Path.NONE or amount <= 0.0:
		return
	match chosen_path:
		Path.MARTIAL_ARTS: body_soul_will_sync = minf(body_soul_will_sync + amount, 100.0)
		Path.CULTIVATION: qi += amount
		Path.MAGIC: magic_circles = maxi(magic_circles, 1)
		Path.KNIGHTHOOD: aura += amount
	ascension_progress = minf(ascension_progress + amount, 100.0)
	progression_changed.emit()
	ascension_changed.emit(ascension_rank, ascension_progress)
	save_to_disk()

func breakthrough() -> bool:
	if not can_breakthrough():
		return false
	ascension_rank += 1
	ascension_progress = 0.0
	ascension_changed.emit(ascension_rank, ascension_progress)
	breakthrough_completed.emit(ascension_rank)
	progression_changed.emit()
	save_to_disk()
	return true

func get_path_name(arabic: bool = false) -> String:
	if arabic:
		match chosen_path:
			Path.MARTIAL_ARTS: return "الفنون القتالية"
			Path.CULTIVATION: return "الزراعة"
			Path.MAGIC: return "السحر"
			Path.KNIGHTHOOD: return "الفروسية"
		return "غير مختار"
	match chosen_path:
		Path.MARTIAL_ARTS: return "Martial Arts"
		Path.CULTIVATION: return "Cultivation"
		Path.MAGIC: return "Magic"
		Path.KNIGHTHOOD: return "Knighthood"
	return "Unchosen"

func get_path_description(path_value: Path, arabic: bool = false) -> String:
	if arabic:
		match path_value:
			Path.MARTIAL_ARTS: return "وحّد الجسد والروح والإرادة."
			Path.CULTIVATION: return "ابنِ الـ Qi الداخلي وتقدم نحو الخلود."
			Path.MAGIC: return "وسّع الدوائر السحرية واملأها بالـ Mana."
			Path.KNIGHTHOOD: return "أتقن السيف وقوِّ الـ Aura."
		return "اختر مصيرك."
	match path_value:
		Path.MARTIAL_ARTS: return "Unite Body, Soul, and Will."
		Path.CULTIVATION: return "Build inner Qi and advance toward immortality."
		Path.MAGIC: return "Expand Magic Circles and fill them with Mana."
		Path.KNIGHTHOOD: return "Master Sword skills and strengthen Aura."
	return "A lone mortal must choose a destiny."

func get_rank_name(rank: int = ascension_rank, arabic: bool = false) -> String:
	var index := clampi(rank - 1, 0, MAX_ASCENSION_RANK - 1)
	var english := [["Mortal Body", "Iron Bone", "Bronze Skin", "Blood Purification", "Soul-Body Unity", "Spirit Meridian", "Heaven Shattering", "Martial Overlord", "Peak Martial Saint"], ["Qi Condensation", "Foundation Establishment", "Core Formation", "Golden Core", "Nascent Soul", "Soul Transformation", "Void Refinement", "Tribulation Transcendence", "Immortal Ascension"], ["1st Circle Apprentice", "2nd Circle Adept", "3rd Circle Mage", "4th Circle Master", "5th Circle Grand Mage", "6th Circle High Mage", "7th Circle Archmage", "8th Circle Grand Archmage", "9th Circle Supreme Archmage"], ["Mortal Squire", "Aura Knight", "Silver Knight", "Gold Knight", "Sword Master", "Grand Knight", "Radiant Knight", "Sovereign Knight", "Sovereign Radiant Knight"]]
	var arabic_names := [["الجسد الفاني", "العظم الحديدي", "الجلد البرونزي", "تنقية الدم", "وحدة الروح والجسد", "مسارات الروح", "تحطيم السماء", "سيد الفنون القتالية", "قديس الفنون القتالية الأسمى"], ["تكثيف الـ Qi", "تأسيس الأساس", "تكوين النواة", "النواة الذهبية", "الروح الوليدة", "تحول الروح", "صقل الفراغ", "عبور المحنة", "الصعود إلى الخلود"], ["متدرب الدائرة الأولى", "متمرس الدائرة الثانية", "ساحر الدائرة الثالثة", "سيد الدائرة الرابعة", "الساحر الأعظم للدائرة الخامسة", "الساحر الأعلى للدائرة السادسة", "رئيس سحرة الدائرة السابعة", "رئيس السحرة الأعظم للدائرة الثامنة", "رئيس السحرة الأعلى للدائرة التاسعة"], ["الفارس المبتدئ", "فارس الـ Aura", "الفارس الفضي", "الفارس الذهبي", "سيد السيف", "الفارس الأعظم", "الفارس المشع", "الفارس السيادي", "الفارس السيادي المشع"]]
	var path_index := maxi(int(chosen_path) - 1, 0)
	return String((arabic_names if arabic else english)[path_index][index])

func get_path_metric(arabic: bool = false) -> String:
	var rank_text := get_rank_name(ascension_rank, arabic)
	if arabic:
		return "%s | التقدم: %d%%" % [rank_text, roundi(ascension_progress)]
	return "%s | Progress: %d%%" % [rank_text, roundi(ascension_progress)]

func get_skill_definitions(arabic: bool = false) -> Array[Dictionary]:
	match chosen_path:
		Path.MARTIAL_ARTS:
			return ([{"id": "iron_body", "name": "الجسد الحديدي", "description": "يزيد الصمود الجسدي.", "cost": 1, "tier": 1, "requires": []}, {"id": "soul_palm", "name": "كف الروح", "description": "يركز قوة الروح في الهجمات.", "cost": 1, "tier": 2, "requires": ["iron_body"]}, {"id": "will_breaker", "name": "كاسر الإرادة", "description": "يحطم عزيمة العدو.", "cost": 2, "tier": 3, "requires": ["soul_palm"]}] if arabic else [{"id": "iron_body", "name": "Iron Body", "description": "Increase physical resilience.", "cost": 1, "tier": 1, "requires": []}, {"id": "soul_palm", "name": "Soul Palm", "description": "Focus Soul power into attacks.", "cost": 1, "tier": 2, "requires": ["iron_body"]}, {"id": "will_breaker", "name": "Will Breaker", "description": "Break through enemy resolve.", "cost": 2, "tier": 3, "requires": ["soul_palm"]}])
		Path.CULTIVATION:
			return ([{"id": "qi_gathering", "name": "جمع الـ Qi", "description": "اجمع الـ Qi الداخلي بكفاءة أكبر.", "cost": 1, "tier": 1, "requires": []}, {"id": "spirit_step", "name": "خطوة الروح", "description": "تحرك بخفة روحية أكبر.", "cost": 1, "tier": 2, "requires": ["qi_gathering"]}, {"id": "immortal_sword_qi", "name": "Qi السيف الخالد", "description": "شكّل الـ Qi في قوة سيف.", "cost": 2, "tier": 3, "requires": ["spirit_step"]}] if arabic else [{"id": "qi_gathering", "name": "Qi Gathering", "description": "Gather inner Qi more efficiently.", "cost": 1, "tier": 1, "requires": []}, {"id": "spirit_step", "name": "Spirit Step", "description": "Move with a lighter spirit.", "cost": 1, "tier": 2, "requires": ["qi_gathering"]}, {"id": "immortal_sword_qi", "name": "Immortal Sword Qi", "description": "Shape Qi into sword power.", "cost": 2, "tier": 3, "requires": ["spirit_step"]}])
		Path.MAGIC:
			return ([{"id": "mana_bolt", "name": "قذيفة Mana", "description": "أطلق قذيفة Mana مركزة.", "cost": 1, "tier": 1, "requires": []}, {"id": "second_circle", "name": "الدائرة الثانية", "description": "افتح دائرة سحرية ثانية.", "cost": 1, "tier": 2, "requires": ["mana_bolt"]}, {"id": "arcane_shield", "name": "الدرع الغامض", "description": "كوّن حاجزًا سحريًا واقيًا.", "cost": 2, "tier": 3, "requires": ["second_circle"]}] if arabic else [{"id": "mana_bolt", "name": "Mana Bolt", "description": "Release a focused Mana projectile.", "cost": 1, "tier": 1, "requires": []}, {"id": "second_circle", "name": "Second Circle", "description": "Unlock a second Magic Circle.", "cost": 1, "tier": 2, "requires": ["mana_bolt"]}, {"id": "arcane_shield", "name": "Arcane Shield", "description": "Form a protective arcane barrier.", "cost": 2, "tier": 3, "requires": ["second_circle"]}])
		Path.KNIGHTHOOD:
			return ([{"id": "aura_slash", "name": "ضربة الـ Aura", "description": "مدد الضربة بطاقة الـ Aura.", "cost": 1, "tier": 1, "requires": []}, {"id": "knight_dash", "name": "اندفاعة الفارس", "description": "اندفع بقوة وانضباط.", "cost": 1, "tier": 2, "requires": ["aura_slash"]}, {"id": "golden_aura", "name": "الـ Aura الذهبية", "description": "أيقظ Aura ذهبية دفاعية.", "cost": 2, "tier": 3, "requires": ["knight_dash"]}] if arabic else [{"id": "aura_slash", "name": "Aura Slash", "description": "Extend a strike with Aura.", "cost": 1, "tier": 1, "requires": []}, {"id": "knight_dash", "name": "Knight Dash", "description": "Dash with disciplined force.", "cost": 1, "tier": 2, "requires": ["aura_slash"]}, {"id": "golden_aura", "name": "Golden Aura", "description": "Awaken a golden defensive Aura.", "cost": 2, "tier": 3, "requires": ["knight_dash"]}])
	return []

func get_skill_definition(skill_id: String, arabic: bool = false) -> Dictionary:
	for definition: Dictionary in get_skill_definitions(arabic):
		if String(definition.get("id", "")) == skill_id:
			return definition
	return {}

func save_to_disk() -> bool:
	if is_loading:
		return true
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(_to_dictionary()))
	file.close()
	return true

func load_from_disk() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		return false
	is_loading = true
	_apply_dictionary(parsed)
	is_loading = false
	_notify_loaded_state()
	return chosen_path != Path.NONE

func _notify_loaded_state() -> void:
	path_selected.emit(chosen_path)
	for stat_name: String in ["strength", "wisdom", "agility", "speed", "willpower"]:
		stat_changed.emit(stat_name, int(get(stat_name)))
	soul_points_changed.emit(soul_points)
	experience_changed.emit(experience, experience_to_next_level)
	ascension_changed.emit(ascension_rank, ascension_progress)
	progression_changed.emit()
	equipment_changed.emit()
	for definition: Dictionary in get_quest_definitions():
		quest_updated.emit(String(definition.get("id", "")))

func reset_save() -> void:
	chosen_path = Path.NONE
	level = 1
	experience = 0
	experience_to_next_level = 100
	soul_points = 0
	current_stage = 1
	equipped_weapon = {}
	equipped_armor = {}
	inventory.clear()
	quest_progress.clear()
	completed_quests.clear()
	ascension_rank = 1
	ascension_progress = 0.0
	strength = 1
	wisdom = 1
	agility = 1
	speed = 1
	willpower = 1
	body_soul_will_sync = 0.0
	qi = 0.0
	magic_circles = 0
	mana = 0.0
	aura = 0.0
	unlocked_skills.clear()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	save_reset.emit()
	path_selected.emit(Path.NONE)
	soul_points_changed.emit(soul_points)
	experience_changed.emit(experience, experience_to_next_level)
	ascension_changed.emit(ascension_rank, ascension_progress)
	equipment_changed.emit()

func _to_dictionary() -> Dictionary:
	return {"chosen_path": int(chosen_path), "level": level, "experience": experience, "experience_to_next_level": experience_to_next_level, "soul_points": soul_points, "current_stage": current_stage, "equipped_weapon": equipped_weapon, "equipped_armor": equipped_armor, "inventory": inventory, "quest_progress": quest_progress, "completed_quests": completed_quests, "ascension_rank": ascension_rank, "ascension_progress": ascension_progress, "strength": strength, "wisdom": wisdom, "agility": agility, "speed": speed, "willpower": willpower, "body_soul_will_sync": body_soul_will_sync, "qi": qi, "magic_circles": magic_circles, "mana": mana, "aura": aura, "unlocked_skills": unlocked_skills.keys()}

func _apply_dictionary(data: Dictionary) -> void:
	chosen_path = clampi(int(data.get("chosen_path", 0)), 0, 4) as Path
	level = maxi(int(data.get("level", 1)), 1)
	experience = maxi(int(data.get("experience", 0)), 0)
	experience_to_next_level = maxi(int(data.get("experience_to_next_level", 100)), 1)
	soul_points = maxi(int(data.get("soul_points", 0)), 0)
	current_stage = maxi(int(data.get("current_stage", 1)), 1)
	equipped_weapon = data.get("equipped_weapon", {}) if data.get("equipped_weapon", {}) is Dictionary else {}
	equipped_armor = data.get("equipped_armor", {}) if data.get("equipped_armor", {}) is Dictionary else {}
	inventory.clear()
	for item in data.get("inventory", []):
		if item is Dictionary: inventory.append(item)
	quest_progress.clear()
	var saved_quest_progress = data.get("quest_progress", {})
	if saved_quest_progress is Dictionary:
		for quest_id in saved_quest_progress.keys():
			quest_progress[String(quest_id)] = int(saved_quest_progress[quest_id])
	completed_quests.clear()
	for quest_id in data.get("completed_quests", []):
		completed_quests.append(String(quest_id))
	ascension_rank = clampi(int(data.get("ascension_rank", 1)), 1, MAX_ASCENSION_RANK)
	ascension_progress = clampf(float(data.get("ascension_progress", 0.0)), 0.0, 100.0)
	strength = maxi(int(data.get("strength", 1)), 1)
	wisdom = maxi(int(data.get("wisdom", 1)), 1)
	agility = maxi(int(data.get("agility", 1)), 1)
	speed = maxi(int(data.get("speed", 1)), 1)
	willpower = maxi(int(data.get("willpower", 1)), 1)
	body_soul_will_sync = maxf(float(data.get("body_soul_will_sync", 0.0)), 0.0)
	qi = maxf(float(data.get("qi", 0.0)), 0.0)
	magic_circles = maxi(int(data.get("magic_circles", 0)), 0)
	mana = maxf(float(data.get("mana", 0.0)), 0.0)
	aura = maxf(float(data.get("aura", 0.0)), 0.0)
	unlocked_skills.clear()
	for skill_id in data.get("unlocked_skills", []):
		unlocked_skills[String(skill_id)] = true
