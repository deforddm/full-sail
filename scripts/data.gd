extends RefCounted
# Game data: islands, their treasures and creatures, and ship upgrades.
# Island positions are local to the island: north is -Z, the ship is moored to the south.
# Treasure rows: name, position, cover ("none", "mound", "boulder"), night only, colour.
# Creature rows: kind ("crab", "gloom", "thorn"), home position.


static func upgrades() -> Array:
	return [
		["pouch", "Bigger snack pouch", 40, "Carry 8 snacks instead of 5"],
		["train1", "Biscuit: stamina training", 60, "Biscuit's energy goes from 5 to 8"],
		["train2", "Biscuit: hauling harness", 60, "Biscuit carries treasure much faster"],
		["sails", "Racing sails", 50, "The ship sails half again as fast"],
		["spyglass", "Brass spyglass", 30, "See how much treasure is left on each island from the sea"],
	]


static func islands() -> Array:
	return [
		{
			"id": "cove", "name": "Pup's Cove", "sea_pos": Vector2(0, 0), "radius": 57.0,
			"locked": false, "seed": 2026, "trees": 34, "rocks": 22, "bushes": 40, "shells": 40,
			"sand": Color(0.93, 0.85, 0.6), "grass": Color(0.35, 0.7, 0.3), "leaf": Color(0.15, 0.6, 0.2),
			"treasures": [
				["Brass Ship Bell", Vector3(7, 0, 36), "none", false, Color(0.95, 0.75, 0.2)],
				["Old Sea Chart", Vector3(-11, 0, 27), "mound", false, Color(0.9, 0.85, 0.6)],
				["Jeweled Goblet", Vector3(15, 0, 15), "none", false, Color(0.9, 0.2, 0.7)],
				["Captain's Spyglass", Vector3(-25, 0, 9), "boulder", false, Color(0.3, 0.8, 1.0)],
				["Ruby Anchor Charm", Vector3(27, 0, -6), "mound", false, Color(1.0, 0.15, 0.2)],
				["Emerald Parrot Statue", Vector3(-8, 0, -13), "none", false, Color(0.1, 0.9, 0.35)],
				["Singing Conch", Vector3(-36, 0, -21), "mound", false, Color(1.0, 0.6, 0.75)],
				["Moon Pearl", Vector3(2, 0, -31), "none", true, Color(0.8, 0.9, 1.0)],
				["Golden Compass", Vector3(31, 0, -31), "none", false, Color(1.0, 0.85, 0.1)],
				["Crown of the Cove", Vector3(-6, 0, -48), "mound", false, Color(1.0, 0.7, 0.0)],
			],
			"creatures": [
				["crab", Vector3(17, 0, 13)], ["crab", Vector3(-10, 0, -15)], ["crab", Vector3(-5, 0, -11)],
				["gloom", Vector3(33, 0, -29)], ["crab", Vector3(-9, 0, -46)], ["gloom", Vector3(-2, 0, -50)],
			],
			"signs": [
				[Vector3(-9, 0, 37), "Walk over shells\nto collect them"],
				[Vector3(4, 0, 33), "Aim at treasure.\nLeft-click sends\nBiscuit to fetch it."],
				[Vector3(-7, 0, 29), "Biscuit barks ! when\nhe smells buried loot"],
				[Vector3(10, 0, 21), "Snapper Crabs!\nSend Biscuit.\nThey sleep at night."],
				[Vector3(-20, 0, 12), "Cracked boulders\ncan be smashed"],
				[Vector3(6, 0, -26), "Something here only\nglows at night"],
				[Vector3(25, 0, -24), "Gloomspikes hunt\nat night.\nCome by day."],
			],
			"stone_rings": [Vector3(2, 0, -31)],
		},
		{
			"id": "jungle", "name": "Tangle Jungle", "sea_pos": Vector2(240, -200), "radius": 70.0,
			"locked": false, "seed": 77, "trees": 95, "rocks": 30, "bushes": 110, "shells": 55,
			"sand": Color(0.86, 0.78, 0.55), "grass": Color(0.16, 0.5, 0.2), "leaf": Color(0.08, 0.42, 0.14),
			"treasures": [
				["Jade Monkey Idol", Vector3(-14, 0, 40), "none", false, Color(0.2, 0.85, 0.5)],
				["Vine-Wrapped Lantern", Vector3(22, 0, 30), "mound", false, Color(1.0, 0.8, 0.3)],
				["Sunstone Mask", Vector3(-38, 0, 12), "boulder", false, Color(1.0, 0.55, 0.1)],
				["Captain Ferro's Hook", Vector3(40, 0, 2), "none", false, Color(0.75, 0.78, 0.85)],
				["Pearl-Inlaid Drum", Vector3(4, 0, -8), "mound", false, Color(0.95, 0.9, 0.85)],
				["Night Orchid Jewel", Vector3(-22, 0, -30), "none", true, Color(0.7, 0.3, 1.0)],
				["Ancient Star Map", Vector3(34, 0, -36), "boulder", false, Color(0.3, 0.5, 1.0)],
				["Tangle King's Scepter", Vector3(0, 0, -58), "mound", false, Color(1.0, 0.2, 0.3)],
			],
			"creatures": [
				["crab", Vector3(-12, 0, 37)], ["thorn", Vector3(38, 0, 5)], ["crab", Vector3(43, 0, -1)],
				["gloom", Vector3(6, 0, -5)], ["thorn", Vector3(-35, 0, 9)], ["gloom", Vector3(31, 0, -33)],
				["thorn", Vector3(3, 0, -54)], ["crab", Vector3(-4, 0, -60)], ["gloom", Vector3(-25, 0, -27)],
			],
			"signs": [
				[Vector3(5, 0, 50), "TANGLE JUNGLE\nThornbacks never sleep.\nBring snacks."],
				[Vector3(-16, 0, -22), "The orchid blooms\nonly at night"],
			],
			"stone_rings": [Vector3(-22, 0, -30)],
		},
		{
			"id": "ember", "name": "Ember Isle", "sea_pos": Vector2(-260, -240), "radius": 65.0,
			"locked": true, "seed": 5, "trees": 0, "rocks": 0, "bushes": 0, "shells": 0,
			"sand": Color(0.25, 0.22, 0.22), "grass": Color(0.35, 0.15, 0.1), "leaf": Color(0.2, 0.2, 0.2),
			"treasures": [], "creatures": [], "signs": [], "stone_rings": [],
		},
	]


static func island(island_id: String) -> Dictionary:
	for def in islands():
		if def["id"] == island_id:
			return def
	return islands()[0]
