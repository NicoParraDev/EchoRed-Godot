extends Node

## Estado global entre menú y partida (dificultad + clase de arma).

var difficulty: String = "Normal"
var weapon_class_index: int = 0
var starting_weapon_index: int = 3
var player_faction: String = "CDT"

const DIFFICULTIES: Array[String] = ["Fácil", "Normal", "Difícil"]

const DIFFICULTY_ENEMY_STATS: Dictionary = {
	"Fácil": {"leg": 5.0, "torso": 8.0, "head": 15.0, "spread": 9.0, "cadence": 1.2, "burst": 2},
	"Normal": {"leg": 8.0, "torso": 12.0, "head": 20.0, "spread": 5.0, "cadence": 0.8, "burst": 3},
	"Difícil": {"leg": 12.0, "torso": 18.0, "head": 35.0, "spread": 2.0, "cadence": 0.5, "burst": 4},
}

const WEAPON_CLASSES: Array[Dictionary] = [
	{
		"name": "ASALTO",
		"description": "Rifles de asalto versátiles para combate a medio alcance",
		"weapons": ["AK-47", "Glock 17"],
		"start_index": 1,
	},
	{
		"name": "FRANCOTIRADOR",
		"description": "Armas de precisión para eliminar objetivos a larga distancia",
		"weapons": ["Mosin-Nagant", "Ballesta"],
		"start_index": 3,
	},
	{
		"name": "APOYO PESADO",
		"description": "Armas de supresión y destrucción masiva",
		"weapons": ["M60", "RPG-7"],
		"start_index": 6,
	},
	{
		"name": "ESCOPETA",
		"description": "Armas de alto daño para combate de corto alcance",
		"weapons": ["Remington 870", "Glock 17"],
		"start_index": 4,
	},
	{
		"name": "SECUNDARIAS",
		"description": "Loadout balanceado con rifle y revólver de respaldo",
		"weapons": ["AK-47", "Colt Python"],
		"start_index": 1,
	},
	{
		"name": "CQC/INFILTRACIÓN",
		"description": "Armas rápidas para combate cercano y operaciones sigilosas",
		"weapons": ["Uzi", "Cuchillo"],
		"start_index": 2,
	},
]

const WEAPON_ICON_PATHS: Dictionary = {
	"AK-47": "res://assets/weapons_icons/ak47_icon.png",
	"Glock 17": "res://assets/weapons_icons/glock17_icon.png",
	"Mosin-Nagant": "res://assets/weapons_icons/mosin_nagant_icon.png",
	"Ballesta": "res://assets/weapons_icons/ballesta_icon.png",
	"M60": "res://assets/weapons_icons/m60_icon.png",
	"RPG-7": "res://assets/weapons_icons/rpg7_icon.png",
	"Remington 870": "res://assets/weapons_icons/remington870_icon.png",
	"Colt Python": "res://assets/weapons_icons/colt_python_icon.png",
	"Uzi": "res://assets/weapons_icons/uzi_icon.png",
	"Cuchillo": "res://assets/weapons_icons/knife_icon.png",
}


func apply_weapon_class(index: int) -> void:
	weapon_class_index = clampi(index, 0, WEAPON_CLASSES.size() - 1)
	starting_weapon_index = WEAPON_CLASSES[weapon_class_index]["start_index"]


func get_enemy_difficulty_stats() -> Dictionary:
	return DIFFICULTY_ENEMY_STATS.get(difficulty, DIFFICULTY_ENEMY_STATS["Normal"])
