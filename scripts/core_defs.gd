class_name CoreDefs
extends RefCounted
## 코어 종류. 시작 화면에서 하나를 골라 판을 시작한다 (SHARD로 구매).
## 코어마다 액티브 스킬이 하나 있고, 쓰면 cooldown초(게임 시간) 동안 다시 못 쓴다.
## skill: "overdrive" (공격력 증가), "freeze" (적 정지), "nova" (충격파), "repair" (수리),
##        "warp" (모든 적을 코어 반대쪽으로 날려 보냄)

const DEFS := {
	"core": {
		"name": "CORE", "color": Color(0.0, 0.95, 1.0), "price": 0,
		"skill": "overdrive", "skill_name": "OVERDRIVE", "cooldown": 105.0,
		"duration": 6.0, "power": 0.6,
		"desc": "OVERDRIVE: all tiles deal +60% damage for 6 seconds.",
	},
	"cryo": {
		"name": "CRYO CORE", "color": Color(0.65, 0.9, 1.0), "price": 15,
		"skill": "freeze", "skill_name": "FREEZE", "cooldown": 90.0,
		"duration": 3.5, "power": 0.0,
		"desc": "FREEZE: every enemy stops moving and attacking for 3.5 seconds.",
	},
	"aegis": {
		"name": "AEGIS CORE", "color": Color(0.7, 1.0, 0.35), "price": 20,
		"skill": "repair", "skill_name": "REPAIR", "cooldown": 120.0,
		"duration": 0.0, "power": 0.5,
		"desc": "REPAIR: every tile recovers 50% of its max HP.",
	},
	"nova": {
		"name": "NOVA CORE", "color": Color(1.0, 0.5, 0.25), "price": 25,
		"skill": "nova", "skill_name": "NOVA", "cooldown": 120.0,
		"duration": 0.0, "power": 0.3, "radius": 560.0,
		"desc": "NOVA: a shockwave takes 30% of max HP from nearby enemies (bosses 10%).",
	},
	## 2스테이지를 깨면 살 수 있다 (StageDefs "core:warp")
	"warp": {
		"name": "WARP CORE", "color": Color(0.85, 0.4, 1.0), "price": 30,
		"skill": "warp", "skill_name": "WARP", "cooldown": 90.0,
		"duration": 0.0, "power": 380.0, "boss_power": 150.0,
		"desc": "WARP: throws every enemy 380 away from the core (bosses 150).",
	},
}

## 시작 화면에 보이는 순서
const ORDER: Array[String] = ["core", "cryo", "aegis", "nova", "warp"]
## NOVA가 보스에게 주는 최대 체력 비율
const NOVA_BOSS_POWER := 0.1


static func get_def(id: String) -> Dictionary:
	return DEFS[id]
