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
		["saddle", "Biscuit: riding saddle", 90, "Press R next to Biscuit to ride him. Very fast!"],
		["coat", "Captain's coat", 120, "Max gets 5 hearts instead of 3"],
		["compass", "Treasure compass", 80, "Points the way to the nearest treasure on an island"],
		["bark2", "Biscuit: thunder bark", 100, "The big bark reaches much further and lasts longer"],
		["parrot", "Pip the parrot", 130, "Pip flies beside Max and fetches every shell nearby"],
		["lucky", "Lucky shell charm", 150, "Every shell is worth double"],
		["feather", "Golden hat feather", 200, "A grand golden feather for Max's hat. Just for show!"],
		["brigantine", "A bigger ship: the Brigantine", 220, "Faster, and strong enough to reach Ember Isle"],
		["galleon", "The mighty Galleon", 400, "The greatest ship afloat. Only it can reach Kraken's Rest"],
	]


# Crew rows: id, name, what they do, hire cost, coat colour, what they say.
static func crew() -> Array:
	return [
		["cook", "Pepper the Cook", "Biscuit slowly gets his energy back on his own", 40, Color(0.95, 0.95, 0.9), "My stew keeps a dog going all day."],
		["navigator", "Nell the Navigator", "Charts the hidden Coral Shoals", 80, Color(0.2, 0.45, 0.85), "I know waters no chart shows."],
		["otto", "Big Otto", "Comes ashore and hauls loose treasure to the ship", 100, Color(0.85, 0.5, 0.15), "I can carry anything. Anything!"],
		["medic", "Doc Juniper", "Max slowly gets his hearts back", 90, Color(0.9, 0.3, 0.35), "A captain should never run out of hearts."],
		["lookout", "Finn the Lookout", "Spots the best loot: every treasure is worth 15 more gold", 120, Color(0.3, 0.7, 0.4), "I can tell gold from brass a mile away."],
		["shipwright", "Tully the Shipwright", "Worn-out deckhands get back up twice as fast", 110, Color(0.6, 0.4, 0.75), "Give me a hammer and the crew never quits."],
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
				["Smuggler's Lockbox", Vector3(-30, 0, 30), "mound", false, Color(0.8, 0.6, 0.3), 0, "bottle"],
			],
			"creatures": [
				["crab", Vector3(17, 0, 13)], ["crab", Vector3(-10, 0, -15)], ["crab", Vector3(-5, 0, -11)],
				["gloom", Vector3(33, 0, -29)], ["crab", Vector3(-9, 0, -46)], ["gloom", Vector3(-2, 0, -50)],
			],
			"signs": [
				[Vector3(-6, 0, 36), "Walk over shells\nto collect them"],
				[Vector3(4, 0, 33), "Aim at treasure.\nLeft-click sends\nBiscuit to fetch it."],
				[Vector3(-7, 0, 29), "Biscuit barks ! when\nhe smells buried loot"],
				[Vector3(10, 0, 21), "Snapper Crabs!\nSend Biscuit.\nThey sleep at night."],
				[Vector3(-20, 0, 12), "Cracked boulders\ncan be smashed"],
				[Vector3(6, 0, -26), "Something here only\nglows at night"],
				[Vector3(25, 0, -24), "Gloomspikes hunt\nat night.\nCome by day."],
			],
			"stone_rings": [Vector3(2, 0, -31)],
			"recruits": [["cook", Vector3(-15, 0, 33)]],
		},
		{
			"id": "jungle", "name": "Tangle Jungle", "sea_pos": Vector2(240, -200), "radius": 70.0,
			"locked": false, "seed": 77, "trees": 95, "rocks": 30, "bushes": 110, "shells": 55,
			"sand": Color(0.86, 0.78, 0.55), "grass": Color(0.1, 0.34, 0.14), "leaf": Color(0.05, 0.3, 0.1),
			"treasures": [
				["Jade Monkey Idol", Vector3(-14, 0, 40), "none", false, Color(0.2, 0.85, 0.5)],
				["Vine-Wrapped Lantern", Vector3(22, 0, 30), "mound", false, Color(1.0, 0.8, 0.3)],
				["Sunstone Mask", Vector3(-38, 0, 12), "boulder", false, Color(1.0, 0.55, 0.1)],
				["Captain Ferro's Hook", Vector3(40, 0, 2), "none", false, Color(0.75, 0.78, 0.85)],
				["Pearl-Inlaid Drum", Vector3(4, 0, -8), "mound", false, Color(0.95, 0.9, 0.85)],
				["Night Orchid Jewel", Vector3(-22, 0, -30), "none", true, Color(0.7, 0.3, 1.0)],
				["Ancient Star Map", Vector3(34, 0, -36), "boulder", false, Color(0.3, 0.5, 1.0)],
				["Tangle King's Scepter", Vector3(0, 0, -58), "mound", false, Color(1.0, 0.2, 0.3), 1],
				["Lost Explorer's Diary", Vector3(-44, 0, -20), "mound", false, Color(0.7, 0.5, 0.9), 0, "bottle"],
			],
			"creatures": [
				["crab", Vector3(-12, 0, 37)], ["thorn", Vector3(38, 0, 5)], ["crab", Vector3(43, 0, -1)],
				["gloom", Vector3(6, 0, -5)], ["thorn", Vector3(-35, 0, 9)], ["gloom", Vector3(31, 0, -33)],
				["thorn", Vector3(3, 0, -54)], ["crab", Vector3(-4, 0, -60)], ["gloom", Vector3(-25, 0, -27)],
			],
			"signs": [
				[Vector3(5, 0, 50), "TANGLE JUNGLE\nThornbacks never sleep.\nPress C: Biscuit barks\nthem dizzy. Bring snacks."],
				[Vector3(-16, 0, -22), "The orchid blooms\nonly at night"],
			],
			"stone_rings": [Vector3(-22, 0, -30)],
			"recruits": [["navigator", Vector3(13, 0, 47)], ["otto", Vector3(-30, 0, -8)]],
		},
		{
			"id": "shoals", "name": "Coral Shoals", "sea_pos": Vector2(60, 300), "radius": 50.0,
			"locked": false, "needs": "navigator", "seed": 314, "trees": 10, "rocks": 34, "bushes": 12, "shells": 60,
			"sand": Color(0.98, 0.8, 0.78), "grass": Color(0.95, 0.6, 0.6), "leaf": Color(0.2, 0.65, 0.55),
			"treasures": [
				["Coral Crown", Vector3(-12, 0, 24), "none", false, Color(1.0, 0.45, 0.5)],
				["Mermaid's Comb", Vector3(20, 0, 16), "mound", false, Color(0.4, 0.9, 0.9)],
				["Sunken Figurehead", Vector3(-28, 0, -4), "boulder", false, Color(0.7, 0.55, 0.3), 1],
				["Glowfish Lamp", Vector3(8, 0, -14), "none", true, Color(0.5, 1.0, 0.7)],
				["Black Pearl", Vector3(30, 0, -22), "mound", false, Color(0.3, 0.25, 0.4)],
				["Admiral's Sabre Hilt", Vector3(-6, 0, -38), "boulder", false, Color(0.9, 0.9, 1.0)],
				["Pirate Queen's Earring", Vector3(-30, 0, 18), "mound", false, Color(1.0, 0.8, 0.3), 0, "bottle"],
			],
			"creatures": [
				["crab", Vector3(-10, 0, 21)], ["crab", Vector3(-14, 0, 27)], ["gloom", Vector3(10, 0, -11)],
				["thorn", Vector3(28, 0, -19)], ["thorn", Vector3(-4, 0, -35)], ["gloom", Vector3(-26, 0, -7)],
				["crab", Vector3(18, 0, 13)],
			],
			"signs": [[Vector3(5, 0, 31), "CORAL SHOALS\nCrabs by day,\nGloomspikes by night,\nThornbacks always."]],
			"stone_rings": [Vector3(8, 0, -14)],
			"recruits": [["medic", Vector3(13, 0, 38)]],
		},
		{
			"id": "ember", "name": "Ember Isle", "sea_pos": Vector2(-260, -240), "radius": 62.0,
			"locked": false, "ship": 2, "seed": 5, "trees": 9, "rocks": 44, "bushes": 0, "shells": 60,
			"sand": Color(0.27, 0.24, 0.24), "grass": Color(0.36, 0.2, 0.16), "leaf": Color(0.3, 0.26, 0.2),
			"volcano": [Vector3(0, 0, -12), 13.0],
			"lava": [
				[Vector3(-14, 0, 22), 3.5], [Vector3(12, 0, 12), 3.0], [Vector3(26, 0, -4), 4.0],
				[Vector3(-28, 0, -6), 3.5], [Vector3(-16, 0, -34), 4.0], [Vector3(18, 0, -36), 3.5],
				[Vector3(38, 0, -24), 3.0], [Vector3(-40, 0, -14), 3.0],
			],
			"treasures": [
				["Obsidian Dagger", Vector3(-8, 0, 30), "none", false, Color(0.2, 0.15, 0.3)],
				["Fire Opal", Vector3(20, 0, 22), "mound", false, Color(1.0, 0.4, 0.1)],
				["Smith's Golden Anvil", Vector3(34, 0, 6), "boulder", false, Color(1.0, 0.8, 0.2)],
				["Dragon-Scale Shield", Vector3(-36, 0, 8), "none", false, Color(0.8, 0.15, 0.15)],
				["Ashen Hourglass", Vector3(-30, 0, -22), "mound", false, Color(0.75, 0.75, 0.7)],
				["Ember Rose", Vector3(28, 0, -18), "none", true, Color(1.0, 0.3, 0.4)],
				["Lava King's Goblet", Vector3(8, 0, -40), "boulder", false, Color(1.0, 0.6, 0.0)],
				["Heart of the Volcano", Vector3(-4, 0, -52), "mound", false, Color(1.0, 0.1, 0.05), 2],
				["Phoenix Feather", Vector3(40, 0, 24), "mound", false, Color(1.0, 0.5, 0.2), 0, "bottle"],
			],
			"creatures": [
				["ember", Vector3(-10, 0, 24)], ["ember", Vector3(-33, 0, 10)], ["thorn", Vector3(31, 0, 8)],
				["gloom", Vector3(30, 0, -15)], ["ember", Vector3(10, 0, -37)], ["thorn", Vector3(-2, 0, -49)],
				["ember", Vector3(-7, 0, -54)], ["gloom", Vector3(-27, 0, -25)],
			],
			"signs": [[Vector3(6, 0, 44), "EMBER ISLE\nKeep out of the lava!\nCinderlings are fast\nand never sleep."]],
			"stone_rings": [Vector3(28, 0, -18)],
			"recruits": [],
		},
		{
			"id": "marsh", "name": "Moonlit Marsh", "sea_pos": Vector2(-330, 90), "radius": 60.0,
			"locked": false, "seed": 1212, "trees": 40, "rocks": 18, "bushes": 90, "shells": 55,
			"sand": Color(0.55, 0.6, 0.5), "grass": Color(0.2, 0.36, 0.38), "leaf": Color(0.3, 0.2, 0.5),
			"treasures": [
				["Firefly Jar", Vector3(-10, 0, 32), "none", true, Color(0.9, 1.0, 0.4)],
				["Bog Witch's Kettle", Vector3(18, 0, 24), "mound", false, Color(0.3, 0.3, 0.35), 2],
				["Moonmoth Brooch", Vector3(-30, 0, 10), "none", true, Color(0.8, 0.7, 1.0)],
				["Silver Frog Prince", Vector3(32, 0, 2), "boulder", false, Color(0.8, 0.85, 0.9)],
				["Will-o'-Wisp Lantern", Vector3(6, 0, -12), "none", true, Color(0.4, 1.0, 0.9)],
				["Sleeping Owl Clock", Vector3(-24, 0, -28), "mound", false, Color(0.75, 0.55, 0.3)],
				["Star-Fall Stone", Vector3(26, 0, -32), "none", true, Color(1.0, 0.95, 0.7)],
				["Queen of the Marsh's Tiara", Vector3(0, 0, -50), "mound", false, Color(0.7, 1.0, 0.8)],
				["Glowworm Crown", Vector3(-38, 0, -14), "mound", false, Color(0.6, 1.0, 0.5), 0, "bottle"],
			],
			"creatures": [
				["gloom", Vector3(-12, 0, 29)], ["crab", Vector3(20, 0, 21)], ["wisp", Vector3(-28, 0, 7)],
				["thorn", Vector3(30, 0, -1)], ["wisp", Vector3(8, 0, -9)], ["crab", Vector3(-22, 0, -25)],
				["wisp", Vector3(24, 0, -29)], ["thorn", Vector3(3, 0, -47)], ["wisp", Vector3(-4, 0, -52)],
			],
			"signs": [[Vector3(6, 0, 41), "MOONLIT MARSH\nSome treasure only\nglows at night.\nRest aboard to wait."]],
			"stone_rings": [Vector3(-10, 0, 32), Vector3(-30, 0, 10), Vector3(6, 0, -12), Vector3(26, 0, -32)],
			"recruits": [["lookout", Vector3(-13, 0, 48)]],
		},
		{
			"id": "frost", "name": "Frostfang Isle", "sea_pos": Vector2(360, 120), "radius": 64.0,
			"locked": false, "ship": 2, "seed": 99, "trees": 22, "rocks": 50, "bushes": 14, "shells": 60,
			"sand": Color(0.82, 0.88, 0.95), "grass": Color(0.95, 0.97, 1.0), "leaf": Color(0.2, 0.45, 0.4),
			"treasures": [
				["Frozen Music Box", Vector3(-12, 0, 34), "none", false, Color(0.6, 0.85, 1.0)],
				["Walrus-Tusk Horn", Vector3(22, 0, 26), "mound", false, Color(0.95, 0.93, 0.85)],
				["Snow Queen's Mirror", Vector3(-36, 0, 8), "boulder", false, Color(0.75, 0.9, 1.0)],
				["Icicle Sword", Vector3(38, 0, 4), "none", false, Color(0.5, 0.8, 1.0)],
				["Explorer's Lost Sled", Vector3(-10, 0, -10), "mound", false, Color(0.7, 0.4, 0.2)],
				["Northern Light Gem", Vector3(20, 0, -24), "none", true, Color(0.4, 1.0, 0.6)],
				["Mammoth's Golden Tusk", Vector3(-34, 0, -30), "boulder", false, Color(1.0, 0.85, 0.3), 3],
				["Heart of Winter", Vector3(2, 0, -54), "mound", false, Color(0.7, 0.95, 1.0)],
				["Yeti's Snow Globe", Vector3(40, 0, -28), "mound", false, Color(0.8, 0.95, 1.0), 0, "bottle"],
			],
			"creatures": [
				["frost", Vector3(-10, 0, 31)], ["crab", Vector3(24, 0, 23)], ["frost", Vector3(-33, 0, 10)],
				["frost", Vector3(36, 0, 7)], ["frost", Vector3(40, 0, 1)], ["gloom", Vector3(22, 0, -21)],
				["frost", Vector3(-31, 0, -28)], ["frost", Vector3(-3, 0, -49)], ["alpha", Vector3(5, 0, -55)],
				["gloom", Vector3(-12, 0, -13)],
			],
			"signs": [[Vector3(6, 0, 45), "FROSTFANG ISLE\nFrostfangs hunt in packs.\nA big crew helps here."]],
			"stone_rings": [Vector3(20, 0, -24)],
			"recruits": [["shipwright", Vector3(13, 0, 52)]],
		},
		{
			"id": "thunder", "name": "Thunder Reef", "sea_pos": Vector2(20, -430), "radius": 58.0,
			"locked": false, "ship": 3, "seed": 4242, "trees": 12, "rocks": 56, "bushes": 10, "shells": 70,
			"sand": Color(0.45, 0.42, 0.5), "grass": Color(0.5, 0.45, 0.2), "leaf": Color(0.6, 0.55, 0.15),
			"lava": [
				[Vector3(-16, 0, 18), 3.0], [Vector3(14, 0, 6), 3.5], [Vector3(-26, 0, -14), 3.5],
				[Vector3(24, 0, -26), 4.0], [Vector3(-6, 0, -34), 3.0],
			],
			"treasures": [
				["Lightning in a Bottle", Vector3(-10, 0, 30), "none", false, Color(1.0, 1.0, 0.4)],
				["Thunder Drum", Vector3(24, 0, 18), "mound", false, Color(0.6, 0.4, 0.8)],
				["Storm Giant's Ring", Vector3(-32, 0, 2), "boulder", false, Color(1.0, 0.8, 0.2)],
				["Cloud-Catcher Net", Vector3(34, 0, -8), "none", false, Color(0.9, 0.95, 1.0)],
				["Midnight Weathervane", Vector3(-18, 0, -26), "none", true, Color(0.5, 0.7, 1.0)],
				["Sky Captain's Goggles", Vector3(12, 0, -38), "mound", false, Color(0.9, 0.6, 0.2)],
				["The Tempest Trident", Vector3(0, 0, -48), "boulder", false, Color(0.3, 0.9, 1.0), 4],
				["Stormcaller's Flute", Vector3(-36, 0, -22), "mound", false, Color(0.6, 0.7, 1.0), 0, "bottle"],
			],
			"creatures": [
				["ember", Vector3(-20, 0, 8)], ["storm", Vector3(26, 0, 15)], ["ember", Vector3(-29, 0, 4)],
				["ember", Vector3(32, 0, -5)], ["storm", Vector3(36, 0, -11)], ["gloom", Vector3(-16, 0, -23)],
				["storm", Vector3(14, 0, -35)], ["ember", Vector3(-6, 0, -42)], ["stormking", Vector3(3, 0, -50)],
			],
			"signs": [[Vector3(6, 0, 39), "THUNDER REEF\nKeep out of the storm pools.\nThe Storm King guards\nthe Tempest Trident."]],
			"stone_rings": [Vector3(-18, 0, -26)],
			"recruits": [],
		},
		final_island(),
		secret_island(),
	]


# A bonus island that only appears on the chart after the First Captain's Crown is found.
static func secret_island() -> Dictionary:
	return {
		"id": "starfall", "name": "Starfall Atoll", "sea_pos": Vector2(-430, -70), "radius": 54.0,
		"locked": false, "ship": 3, "secret": true, "seed": 7777, "trees": 14, "rocks": 30, "bushes": 26, "shells": 80,
		"sand": Color(0.32, 0.3, 0.5), "grass": Color(0.2, 0.25, 0.5), "leaf": Color(0.5, 0.4, 0.9),
		"lava": [],
		"treasures": [
			["Fallen Star Core", Vector3(-12, 0, 28), "none", false, Color(1.0, 0.95, 0.5)],
			["Comet Tail Ribbon", Vector3(24, 0, 16), "mound", false, Color(0.5, 0.9, 1.0)],
			["Moon Moth Lantern", Vector3(-30, 0, 4), "none", true, Color(0.8, 0.9, 1.0)],
			["Stargazer's Telescope", Vector3(32, 0, -10), "boulder", false, Color(0.9, 0.7, 0.3)],
			["Constellation Map", Vector3(-20, 0, -24), "mound", false, Color(0.6, 0.6, 1.0)],
			["Wishing Stone", Vector3(14, 0, -32), "none", true, Color(1.0, 0.6, 0.9)],
			["The Sleeping Sun", Vector3(0, 0, -42), "none", false, Color(1.0, 0.75, 0.1), 5],
		],
		"creatures": [
			["wisp", Vector3(-10, 0, 25)], ["alpha", Vector3(26, 0, 13)], ["wisp", Vector3(-28, 0, 1)],
			["storm", Vector3(30, 0, -7)], ["gloom", Vector3(-18, 0, -21)], ["wisp", Vector3(12, 0, -29)],
			["wisp", Vector3(-9, 0, -33)], ["starboss", Vector3(0, 0, -38)],
		],
		"signs": [[Vector3(6, 0, 35), "STARFALL ATOLL\nWhere the shooting stars land.\nThe Star Guardian watches\nover the Sleeping Sun.\nBring 5 deckhands to lift it."]],
		"stone_rings": [Vector3(-30, 0, 4), Vector3(14, 0, -32)],
		"recruits": [],
	}


static func final_island() -> Dictionary:
	return {
		"id": "kraken", "name": "Kraken's Rest", "sea_pos": Vector2(-90, 400), "radius": 55.0,
		"locked": false, "ship": 3, "finale": true, "seed": 808, "trees": 16, "rocks": 46, "bushes": 20, "shells": 70,
		"sand": Color(0.6, 0.62, 0.7), "grass": Color(0.3, 0.4, 0.55), "leaf": Color(0.25, 0.5, 0.6),
		"lava": [],
		"treasures": [
			["Kraken's Tooth", Vector3(-14, 0, 26), "none", false, Color(0.9, 0.9, 0.8)],
			["Storm Bottle", Vector3(22, 0, 14), "mound", false, Color(0.4, 0.6, 1.0)],
			["Ghost Captain's Lantern", Vector3(-30, 0, -2), "none", true, Color(0.6, 1.0, 0.9)],
			["Siren's Harp", Vector3(30, 0, -16), "boulder", false, Color(1.0, 0.85, 0.4)],
			["Chest of a Thousand Coins", Vector3(-18, 0, -30), "mound", false, Color(1.0, 0.8, 0.1), 4],
			["The First Captain's Crown", Vector3(0, 0, -44), "none", false, Color(1.0, 0.9, 0.3)],
			["Kraken's Golden Egg", Vector3(34, 0, 10), "mound", false, Color(1.0, 0.85, 0.2), 0, "bottle"],
		],
		"creatures": [
			["thorn", Vector3(-12, 0, 23)], ["ember", Vector3(24, 0, 11)], ["gloom", Vector3(-28, 0, -4)],
			["ember", Vector3(28, 0, -13)], ["thorn", Vector3(-16, 0, -27)], ["crab", Vector3(-20, 0, -33)],
			["boss", Vector3(0, 0, -40)],
		],
		"signs": [[Vector3(6, 0, 36), "KRAKEN'S REST\nOld Snapjaw guards\nthe First Captain's Crown.\nBring every snack you have."]],
		"stone_rings": [Vector3(0, 0, -44), Vector3(-30, 0, -2)],
		"recruits": [],
	}


static func island(island_id: String) -> Dictionary:
	for def in islands():
		if def["id"] == island_id:
			return def
	return islands()[0]

# A fun line about each treasure, shown when it comes aboard and in the treasure log.
static func lore(treasure_name: String) -> String:
	var lines: Dictionary = {
		"Brass Ship Bell": "It still rings when the tide comes in.",
		"Old Sea Chart": "Somebody drew a sea monster in the corner.",
		"Jeweled Goblet": "Fit for a pirate king's lemonade.",
		"Captain's Spyglass": "Shows faraway things, and a few smudges.",
		"Ruby Anchor Charm": "Too small to hold a ship. Just right for luck.",
		"Emerald Parrot Statue": "It almost looks ready to squawk.",
		"Singing Conch": "Hold it to your ear and it hums a sea song.",
		"Moon Pearl": "It only shines when the moon is out.",
		"Golden Compass": "The needle always points to adventure.",
		"Crown of the Cove": "Worn by the very first crab catcher.",
		"Smuggler's Lockbox": "Rattles when you shake it. What is inside?",
		"Jade Monkey Idol": "The monkeys say it is the best climber of all.",
		"Vine-Wrapped Lantern": "The jungle tried to keep this one.",
		"Sunstone Mask": "Warm to the touch, even at night.",
		"Captain Ferro's Hook": "He swapped it for a spoon. Much better for soup.",
		"Pearl-Inlaid Drum": "Boom, boom, splash!",
		"Night Orchid Jewel": "A flower that blooms in the dark.",
		"Ancient Star Map": "It shows stars nobody has named yet.",
		"Tangle King's Scepter": "Careful, it is still a little thorny.",
		"Lost Explorer's Diary": "The last page says: found snacks, staying forever.",
		"Coral Crown": "Grown slowly, one tide at a time.",
		"Mermaid's Comb": "Never tangles, even underwater.",
		"Sunken Figurehead": "She has seen every ocean there is.",
		"Glowfish Lamp": "No batteries, just one very bright fish.",
		"Black Pearl": "As dark as the bottom of the sea.",
		"Admiral's Sabre Hilt": "The blade is long gone. The sparkle is not.",
		"Pirate Queen's Earring": "She only ever needed one.",
		"Obsidian Dagger": "Made of cooled lava. Sharp as a fib.",
		"Fire Opal": "There is a tiny flame dancing inside.",
		"Smith's Golden Anvil": "Too soft for hammering, too shiny to mind.",
		"Dragon-Scale Shield": "Nobody has seen the dragon. Yet.",
		"Ashen Hourglass": "It counts time in volcano naps.",
		"Ember Rose": "A flower that never wilts and never cools.",
		"Lava King's Goblet": "Do not ask what he drank from it.",
		"Heart of the Volcano": "It thumps, very slowly.",
		"Phoenix Feather": "Tickles, and glows when it does.",
		"Firefly Jar": "The lid has air holes. They are happy in there.",
		"Bog Witch's Kettle": "Still smells a bit like swamp tea.",
		"Moonmoth Brooch": "Its wings flutter when nobody is looking.",
		"Silver Frog Prince": "No kissing needed. He is happy as a frog.",
		"Will-o'-Wisp Lantern": "The light inside likes to play hide and seek.",
		"Sleeping Owl Clock": "It hoots the hour, but only at night.",
		"Star-Fall Stone": "A piece of the sky that got sleepy.",
		"Queen of the Marsh's Tiara": "Decorated with real dewdrops.",
		"Glowworm Crown": "The world's gentlest night light.",
		"Frozen Music Box": "It plays one icy little tune.",
		"Walrus-Tusk Horn": "One toot can be heard across the whole island.",
		"Snow Queen's Mirror": "Everyone looks a bit frosty in it.",
		"Icicle Sword": "Never melts. Nobody knows why.",
		"Explorer's Lost Sled": "Still fast. Still missing its explorer.",
		"Northern Light Gem": "The whole night sky, folded up small.",
		"Mammoth's Golden Tusk": "The mammoth must have been enormous.",
		"Heart of Winter": "The coldest thing you will ever carry.",
		"Yeti's Snow Globe": "Shake it and it snows on a tiny yeti.",
		"Lightning in a Bottle": "Please do not open the bottle.",
		"Thunder Drum": "Play it softly, or else.",
		"Storm Giant's Ring": "It would fit around Biscuit like a hoop.",
		"Cloud-Catcher Net": "Catches clouds. Does not catch rain.",
		"Midnight Weathervane": "Points to where the next storm is hiding.",
		"Sky Captain's Goggles": "For flying ships. Yes, flying ones.",
		"The Tempest Trident": "The Storm King would like it back.",
		"Stormcaller's Flute": "One note for wind, two for rain.",
		"Fallen Star Core": "Still warm from the trip down.",
		"Comet Tail Ribbon": "It never stops fluttering.",
		"Moon Moth Lantern": "Lit by a moth who loves the moon.",
		"Stargazer's Telescope": "You can see tomorrow's stars through it.",
		"Constellation Map": "There is a dog-shaped one. It looks like Biscuit.",
		"Wishing Stone": "One wish only. Choose well, Captain.",
		"The Sleeping Sun": "Shh. Do not wake it up.",
		"Kraken's Tooth": "It lost this one biting an island.",
		"Storm Bottle": "A whole storm, corked up tight.",
		"Ghost Captain's Lantern": "It lights the way for ships that are not there.",
		"Siren's Harp": "Plays the prettiest song on the sea.",
		"Chest of a Thousand Coins": "Somebody counted. It is one thousand and two.",
		"The First Captain's Crown": "Worn by the greatest treasure hunter of all. That is you.",
		"Kraken's Golden Egg": "Let us hope it does not hatch on the ship.",
	}
	return str(lines.get(treasure_name, ""))
