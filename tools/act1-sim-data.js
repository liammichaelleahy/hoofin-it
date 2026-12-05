// Made by the act 1 sim (godot/scripts/sim_act1.gd). Run it again to refresh; don't edit by hand.
window.SIM = {
	"act1_end_hooves": 70,
	"assumptions": {
		"ACT1_END_HOOVES": 70,
		"ACT1_RECIPES": [
			"dough",
			"caramel"
		],
		"CLOVEN_WORK": 1.0,
		"FIND_PULLED": 0.9,
		"HURT_CHANCE": [
			0.25,
			0.12,
			0.05
		],
		"NAILS": 6,
		"NEAT_CHANCE": [
			0.5,
			0.7,
			0.85
		],
		"SECS_BETWEEN_HOOVES": 2.3,
		"SECS_EVENING": 90.0,
		"SECS_PER_FIND": 3.0,
		"SECS_PER_TAP": 0.6,
		"SECS_PICK": [
			30.0,
			22.0,
			14.0,
			7.0
		],
		"SECS_RAG": [
			5.0,
			4.0,
			3.0,
			1.0
		],
		"SECS_SHOE_OFF": 4.0,
		"SECS_SHOE_SET": 3.0,
		"SECS_SHOPPING": 15.0,
		"SECS_TRIM": [
			18.0,
			12.0,
			6.0
		],
		"SEED": 0,
		"SIZE_WORK_EXPONENT": 0.0,
		"SLOW_FACTOR": 1.3,
		"SPREAD_RUNS": 300
	},
	"data": {
		"animals": [
			{
				"bonus": 20.0,
				"breed": "Quarter Horse",
				"cloven": false,
				"maxed_secs": 26.9,
				"pay": 12.0,
				"shod": true,
				"starter_secs": 73.1,
				"unlock": 0
			},
			{
				"bonus": 37.0,
				"breed": "Draft Cross",
				"cloven": false,
				"maxed_secs": 26.9,
				"pay": 22.0,
				"shod": true,
				"starter_secs": 73.1,
				"unlock": 32
			},
			{
				"bonus": 50.0,
				"breed": "Clydesdale",
				"cloven": false,
				"maxed_secs": 26.9,
				"pay": 30.0,
				"shod": true,
				"starter_secs": 73.1,
				"unlock": 54
			},
			{
				"bonus": 17.0,
				"breed": "Pony",
				"cloven": false,
				"maxed_secs": 26.9,
				"pay": 10.0,
				"shod": true,
				"starter_secs": 73.1,
				"unlock": 6
			},
			{
				"bonus": 23.0,
				"breed": "Donkey",
				"cloven": false,
				"maxed_secs": 26.9,
				"pay": 14.0,
				"shod": true,
				"starter_secs": 73.1,
				"unlock": 14
			},
			{
				"bonus": 27.0,
				"breed": "Goat",
				"cloven": true,
				"maxed_secs": 16.3,
				"pay": 16.0,
				"shod": false,
				"starter_secs": 55.3,
				"unlock": 22
			},
			{
				"bonus": 42.0,
				"breed": "Cow",
				"cloven": true,
				"maxed_secs": 16.3,
				"pay": 25.0,
				"shod": false,
				"starter_secs": 55.3,
				"unlock": 42
			}
		],
		"finds": {
			"arrow": {
				"name": "Arrowhead",
				"value": 95
			},
			"cap": {
				"name": "Bottle cap",
				"value": 5
			},
			"coin": {
				"name": "Old coin",
				"value": 40
			},
			"earring": {
				"name": "Lost earring",
				"value": 120
			},
			"nail": {
				"name": "Horseshoe nail",
				"value": 2
			},
			"nugget": {
				"name": "Gold nugget",
				"value": 450
			},
			"ring": {
				"name": "Antique ring",
				"value": 300
			}
		},
		"recipes": [
			{
				"effect": "Pay +15% per hoof",
				"name": "Cookie dough",
				"price": 60
			},
			{
				"effect": "Neat-trim bonus x3",
				"name": "Caramel swirl",
				"price": 150
			},
			{
				"effect": "Better find luck",
				"name": "Honeycomb",
				"price": 400
			},
			{
				"effect": "Full-horse bonus x1.5",
				"name": "Marshmallow shoes",
				"price": 500
			}
		],
		"start_coins": 40,
		"tools": [
			{
				"line": "Hoof pick",
				"name": "Loop knife",
				"price": 50
			},
			{
				"line": "Hoof pick",
				"name": "Hoof knife",
				"price": 150
			},
			{
				"line": "Hoof pick",
				"name": "Hoof grinder",
				"price": 300
			},
			{
				"line": "Trimming",
				"name": "Hoof rasp",
				"price": 60
			},
			{
				"line": "Trimming",
				"name": "Electric trimmer",
				"price": 180
			},
			{
				"line": "Hoof care",
				"name": "Hoof hardener",
				"price": 50
			},
			{
				"line": "Hoof care",
				"name": "Tough hoof balm",
				"price": 120
			},
			{
				"line": "Shoeing",
				"name": "Driving hammer",
				"price": 70
			},
			{
				"line": "Shoeing",
				"name": "Power nailer",
				"price": 160
			}
		]
	},
	"made": "2026-12-05 10:01:08",
	"runs": [
		{
			"act_end": {
				"coins": 5598,
				"day": 5,
				"day_frac": 4.05,
				"earned": 6908,
				"hoof": 70,
				"hours": 0.77,
				"into_day": 0.05,
				"min": 46.28
			},
			"all_tools": {
				"coins": 141,
				"day": 2,
				"day_frac": 1.82,
				"earned": 1241,
				"hoof": 20,
				"hours": 0.34,
				"into_day": 0.82,
				"min": 20.65
			},
			"by_source": {
				"bonus": 473,
				"finds": 4641,
				"neat": 496,
				"pay": 1298
			},
			"days": [
				{
					"bonus": 40,
					"bought": [
						"Loop knife",
						"Hoof hardener",
						"Hoof rasp",
						"Driving hammer",
						"Tough hoof balm"
					],
					"day": 1,
					"earned": 351,
					"end_coins": 41,
					"finds": 181,
					"hooves": 9,
					"neat": 24,
					"partial": false,
					"pay": 106,
					"secs_per_hoof": 63.23,
					"start_coins": 40,
					"tools": {
						"hammer": 1,
						"hard": 2,
						"pick": 1,
						"trim": 1
					},
					"work_secs": 548.4
				},
				{
					"bonus": 80,
					"bought": [
						"Hoof knife",
						"Power nailer",
						"Electric trimmer",
						"Hoof grinder",
						"Cookie dough",
						"Caramel swirl"
					],
					"day": 2,
					"earned": 989,
					"end_coins": 30,
					"finds": 679,
					"hooves": 15,
					"neat": 52,
					"partial": false,
					"pay": 178,
					"secs_per_hoof": 37.38,
					"start_coins": 41,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 526.2
				},
				{
					"bonus": 183,
					"bought": [],
					"day": 3,
					"earned": 2987,
					"end_coins": 3017,
					"finds": 2056,
					"hooves": 25,
					"neat": 240,
					"partial": false,
					"pay": 508,
					"secs_per_hoof": 22.52,
					"start_coins": 30,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 505.4
				},
				{
					"bonus": 170,
					"bought": [],
					"day": 4,
					"earned": 2426,
					"end_coins": 5443,
					"finds": 1605,
					"hooves": 20,
					"neat": 180,
					"partial": false,
					"pay": 471,
					"secs_per_hoof": 28.08,
					"start_coins": 3017,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 515.6
				},
				{
					"bonus": 0,
					"bought": [],
					"day": 5,
					"earned": 155,
					"end_coins": 5598,
					"finds": 120,
					"hooves": 1,
					"neat": 0,
					"partial": true,
					"pay": 35,
					"secs_per_hoof": 29.9,
					"start_coins": 5443,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 27.6
				}
			],
			"earned": 6908,
			"end_coins": 5598,
			"events": [
				{
					"coins": 12,
					"day": 1,
					"hoof": 1,
					"kind": "tool",
					"min": 1.53,
					"note": "$50",
					"what": "Loop knife"
				},
				{
					"coins": 30,
					"day": 1,
					"hoof": 3,
					"kind": "tool",
					"min": 3.97,
					"note": "$50",
					"what": "Hoof hardener"
				},
				{
					"coins": 13,
					"day": 1,
					"hoof": 4,
					"kind": "tool",
					"min": 5.39,
					"note": "$60",
					"what": "Hoof rasp"
				},
				{
					"coins": 163,
					"day": 1,
					"hoof": 6,
					"kind": "unlock",
					"min": 7.42,
					"note": "",
					"what": "Pony"
				},
				{
					"coins": 93,
					"day": 1,
					"hoof": 6,
					"kind": "tool",
					"min": 7.67,
					"note": "$70",
					"what": "Driving hammer"
				},
				{
					"coins": 27,
					"day": 1,
					"hoof": 8,
					"kind": "tool",
					"min": 9.79,
					"note": "$120",
					"what": "Tough hoof balm"
				},
				{
					"coins": 27,
					"day": 1,
					"hoof": 9,
					"kind": "animal",
					"min": 9.83,
					"note": "unlocks at 6 hooves",
					"what": "Pony"
				},
				{
					"coins": 369,
					"day": 2,
					"hoof": 11,
					"kind": "tool",
					"min": 14.31,
					"note": "$150",
					"what": "Hoof knife"
				},
				{
					"coins": 209,
					"day": 2,
					"hoof": 11,
					"kind": "tool",
					"min": 14.56,
					"note": "$160",
					"what": "Power nailer"
				},
				{
					"coins": 29,
					"day": 2,
					"hoof": 11,
					"kind": "tool",
					"min": 14.81,
					"note": "$180",
					"what": "Electric trimmer"
				},
				{
					"coins": 185,
					"day": 2,
					"hoof": 14,
					"kind": "unlock",
					"min": 16.71,
					"note": "",
					"what": "Donkey"
				},
				{
					"coins": 230,
					"day": 2,
					"hoof": 17,
					"kind": "animal",
					"min": 17.94,
					"note": "unlocks at 14 hooves",
					"what": "Donkey"
				},
				{
					"coins": 141,
					"day": 2,
					"hoof": 20,
					"kind": "tool",
					"min": 20.65,
					"note": "$300",
					"what": "Hoof grinder"
				},
				{
					"coins": 187,
					"day": 2,
					"hoof": 22,
					"kind": "unlock",
					"min": 21.65,
					"note": "",
					"what": "Goat"
				},
				{
					"coins": 180,
					"day": 2,
					"hoof": 24,
					"kind": "recipe",
					"min": 22.58,
					"note": "$60",
					"what": "Cookie dough"
				},
				{
					"coins": 30,
					"day": 2,
					"hoof": 24,
					"kind": "recipe",
					"min": 22.58,
					"note": "$150",
					"what": "Caramel swirl"
				},
				{
					"coins": 30,
					"day": 3,
					"hoof": 25,
					"kind": "animal",
					"min": 24.08,
					"note": "unlocks at 22 hooves",
					"what": "Goat"
				},
				{
					"coins": 1157,
					"day": 3,
					"hoof": 32,
					"kind": "unlock",
					"min": 26.62,
					"note": "",
					"what": "Draft Cross"
				},
				{
					"coins": 1157,
					"day": 3,
					"hoof": 33,
					"kind": "animal",
					"min": 26.65,
					"note": "unlocks at 32 hooves",
					"what": "Draft Cross"
				},
				{
					"coins": 1833,
					"day": 3,
					"hoof": 42,
					"kind": "unlock",
					"min": 31.05,
					"note": "",
					"what": "Cow"
				},
				{
					"coins": 1960,
					"day": 3,
					"hoof": 45,
					"kind": "animal",
					"min": 31.68,
					"note": "unlocks at 42 hooves",
					"what": "Cow"
				},
				{
					"coins": 3791,
					"day": 4,
					"hoof": 54,
					"kind": "unlock",
					"min": 37.21,
					"note": "",
					"what": "Clydesdale"
				},
				{
					"coins": 4394,
					"day": 4,
					"hoof": 57,
					"kind": "animal",
					"min": 37.94,
					"note": "unlocks at 54 hooves",
					"what": "Clydesdale"
				},
				{
					"coins": 5598,
					"day": 5,
					"hoof": 70,
					"kind": "end",
					"min": 46.28,
					"note": "",
					"what": "Act 1 ends (act 2's first animal arrives)"
				}
			],
			"find_pulled": 0.9,
			"first_hoof_secs": 76.8,
			"key": "steady",
			"label": "Steady player",
			"last_hoof_secs": 27.6,
			"recipes_at_end": {
				"caramel": true,
				"dough": true,
				"honey": false,
				"marsh": false
			},
			"seed": 86,
			"series": [
				{
					"coins": 40,
					"day": 1,
					"earned": 0,
					"hoof": 0,
					"min": 0.0
				},
				{
					"animal": "Quarter Horse",
					"coins": 62,
					"day": 1,
					"earned": 22,
					"hoof": 1,
					"min": 1.28,
					"secs": 76.8
				},
				{
					"bought": "Loop knife",
					"coins": 12,
					"day": 1,
					"earned": 22,
					"hoof": 1,
					"min": 1.53
				},
				{
					"animal": "Quarter Horse",
					"coins": 28,
					"day": 1,
					"earned": 38,
					"hoof": 2,
					"min": 2.6,
					"secs": 61.8
				},
				{
					"animal": "Quarter Horse",
					"coins": 80,
					"day": 1,
					"earned": 90,
					"hoof": 3,
					"min": 3.72,
					"secs": 64.8
				},
				{
					"bought": "Hoof hardener",
					"coins": 30,
					"day": 1,
					"earned": 90,
					"hoof": 3,
					"min": 3.97
				},
				{
					"animal": "Quarter Horse",
					"coins": 73,
					"day": 1,
					"earned": 133,
					"hoof": 4,
					"min": 5.14,
					"secs": 67.8
				},
				{
					"bought": "Hoof rasp",
					"coins": 13,
					"day": 1,
					"earned": 133,
					"hoof": 4,
					"min": 5.39
				},
				{
					"animal": "Quarter Horse",
					"coins": 27,
					"day": 1,
					"earned": 147,
					"hoof": 5,
					"min": 6.4,
					"secs": 58.8
				},
				{
					"animal": "Quarter Horse",
					"coins": 163,
					"day": 1,
					"earned": 283,
					"hoof": 6,
					"min": 7.42,
					"secs": 58.8
				},
				{
					"bought": "Driving hammer",
					"coins": 93,
					"day": 1,
					"earned": 283,
					"hoof": 6,
					"min": 7.67
				},
				{
					"animal": "Quarter Horse",
					"coins": 111,
					"day": 1,
					"earned": 301,
					"hoof": 7,
					"min": 8.63,
					"secs": 55.2
				},
				{
					"animal": "Quarter Horse",
					"coins": 147,
					"day": 1,
					"earned": 337,
					"hoof": 8,
					"min": 9.54,
					"secs": 52.2
				},
				{
					"bought": "Tough hoof balm",
					"coins": 27,
					"day": 1,
					"earned": 337,
					"hoof": 8,
					"min": 9.79
				},
				{
					"animal": "Pony",
					"coins": 41,
					"day": 1,
					"earned": 351,
					"hoof": 9,
					"min": 10.7,
					"secs": 52.2
				},
				{
					"animal": "Pony",
					"coins": 55,
					"day": 2,
					"earned": 365,
					"hoof": 10,
					"min": 13.11,
					"secs": 52.2
				},
				{
					"animal": "Pony",
					"coins": 519,
					"day": 2,
					"earned": 829,
					"hoof": 11,
					"min": 14.06,
					"secs": 55.2
				},
				{
					"bought": "Hoof knife",
					"coins": 369,
					"day": 2,
					"earned": 829,
					"hoof": 11,
					"min": 14.31
				},
				{
					"bought": "Power nailer",
					"coins": 209,
					"day": 2,
					"earned": 829,
					"hoof": 11,
					"min": 14.56
				},
				{
					"bought": "Electric trimmer",
					"coins": 29,
					"day": 2,
					"earned": 829,
					"hoof": 11,
					"min": 14.81
				},
				{
					"animal": "Pony",
					"coins": 155,
					"day": 2,
					"earned": 955,
					"hoof": 12,
					"min": 15.46,
					"secs": 36.6
				},
				{
					"animal": "Pony",
					"coins": 171,
					"day": 2,
					"earned": 971,
					"hoof": 13,
					"min": 16.11,
					"secs": 36.6
				},
				{
					"animal": "Pony",
					"coins": 185,
					"day": 2,
					"earned": 985,
					"hoof": 14,
					"min": 16.71,
					"secs": 33.6
				},
				{
					"animal": "Pony",
					"coins": 199,
					"day": 2,
					"earned": 999,
					"hoof": 15,
					"min": 17.31,
					"secs": 33.6
				},
				{
					"animal": "Pony",
					"coins": 230,
					"day": 2,
					"earned": 1030,
					"hoof": 16,
					"min": 17.91,
					"secs": 33.6
				},
				{
					"animal": "Donkey",
					"coins": 248,
					"day": 2,
					"earned": 1048,
					"hoof": 17,
					"min": 18.5,
					"secs": 33.6
				},
				{
					"animal": "Donkey",
					"coins": 262,
					"day": 2,
					"earned": 1062,
					"hoof": 18,
					"min": 19.15,
					"secs": 36.6
				},
				{
					"animal": "Donkey",
					"coins": 280,
					"day": 2,
					"earned": 1080,
					"hoof": 19,
					"min": 19.75,
					"secs": 33.6
				},
				{
					"animal": "Donkey",
					"coins": 441,
					"day": 2,
					"earned": 1241,
					"hoof": 20,
					"min": 20.4,
					"secs": 36.6
				},
				{
					"bought": "Hoof grinder",
					"coins": 141,
					"day": 2,
					"earned": 1241,
					"hoof": 20,
					"min": 20.65
				},
				{
					"animal": "Donkey",
					"coins": 164,
					"day": 2,
					"earned": 1264,
					"hoof": 21,
					"min": 21.15,
					"secs": 27.6
				},
				{
					"animal": "Donkey",
					"coins": 187,
					"day": 2,
					"earned": 1287,
					"hoof": 22,
					"min": 21.65,
					"secs": 27.6
				},
				{
					"animal": "Donkey",
					"coins": 205,
					"day": 2,
					"earned": 1305,
					"hoof": 23,
					"min": 22.09,
					"secs": 24.6
				},
				{
					"animal": "Donkey",
					"coins": 240,
					"day": 2,
					"earned": 1340,
					"hoof": 24,
					"min": 22.54,
					"secs": 24.6
				},
				{
					"bought": "Cookie dough",
					"coins": 180,
					"day": 2,
					"earned": 1340,
					"hoof": 24,
					"min": 22.58
				},
				{
					"bought": "Caramel swirl",
					"coins": 30,
					"day": 2,
					"earned": 1340,
					"hoof": 24,
					"min": 22.58
				},
				{
					"animal": "Goat",
					"coins": 185,
					"day": 3,
					"earned": 1495,
					"hoof": 25,
					"min": 24.41,
					"secs": 20.0
				},
				{
					"animal": "Goat",
					"coins": 350,
					"day": 3,
					"earned": 1660,
					"hoof": 26,
					"min": 24.79,
					"secs": 20.0
				},
				{
					"animal": "Goat",
					"coins": 680,
					"day": 3,
					"earned": 1990,
					"hoof": 27,
					"min": 25.11,
					"secs": 17.0
				},
				{
					"animal": "Goat",
					"coins": 737,
					"day": 3,
					"earned": 2047,
					"hoof": 28,
					"min": 25.38,
					"secs": 14.0
				},
				{
					"animal": "Goat",
					"coins": 850,
					"day": 3,
					"earned": 2160,
					"hoof": 29,
					"min": 25.7,
					"secs": 17.0
				},
				{
					"animal": "Goat",
					"coins": 975,
					"day": 3,
					"earned": 2285,
					"hoof": 30,
					"min": 26.02,
					"secs": 17.0
				},
				{
					"animal": "Goat",
					"coins": 1100,
					"day": 3,
					"earned": 2410,
					"hoof": 31,
					"min": 26.34,
					"secs": 17.0
				},
				{
					"animal": "Goat",
					"coins": 1157,
					"day": 3,
					"earned": 2467,
					"hoof": 32,
					"min": 26.62,
					"secs": 14.0
				},
				{
					"animal": "Draft Cross",
					"coins": 1194,
					"day": 3,
					"earned": 2504,
					"hoof": 33,
					"min": 27.06,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 1219,
					"day": 3,
					"earned": 2529,
					"hoof": 34,
					"min": 27.51,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 1258,
					"day": 3,
					"earned": 2568,
					"hoof": 35,
					"min": 28.01,
					"secs": 27.6
				},
				{
					"animal": "Draft Cross",
					"coins": 1332,
					"day": 3,
					"earned": 2642,
					"hoof": 36,
					"min": 28.46,
					"secs": 24.6
				},
				{
					"animal": "Donkey",
					"coins": 1360,
					"day": 3,
					"earned": 2670,
					"hoof": 37,
					"min": 28.91,
					"secs": 24.6
				},
				{
					"animal": "Donkey",
					"coins": 1374,
					"day": 3,
					"earned": 2684,
					"hoof": 38,
					"min": 29.36,
					"secs": 24.6
				},
				{
					"animal": "Donkey",
					"coins": 1502,
					"day": 3,
					"earned": 2812,
					"hoof": 39,
					"min": 29.9,
					"secs": 30.6
				},
				{
					"animal": "Donkey",
					"coins": 1653,
					"day": 3,
					"earned": 2963,
					"hoof": 40,
					"min": 30.45,
					"secs": 30.6
				},
				{
					"animal": "Goat",
					"coins": 1683,
					"day": 3,
					"earned": 2993,
					"hoof": 41,
					"min": 30.72,
					"secs": 14.0
				},
				{
					"animal": "Goat",
					"coins": 1833,
					"day": 3,
					"earned": 3143,
					"hoof": 42,
					"min": 31.05,
					"secs": 17.0
				},
				{
					"animal": "Goat",
					"coins": 1863,
					"day": 3,
					"earned": 3173,
					"hoof": 43,
					"min": 31.32,
					"secs": 14.0
				},
				{
					"animal": "Goat",
					"coins": 1960,
					"day": 3,
					"earned": 3270,
					"hoof": 44,
					"min": 31.64,
					"secs": 17.0
				},
				{
					"animal": "Cow",
					"coins": 2451,
					"day": 3,
					"earned": 3761,
					"hoof": 45,
					"min": 31.96,
					"secs": 17.0
				},
				{
					"animal": "Cow",
					"coins": 2492,
					"day": 3,
					"earned": 3802,
					"hoof": 46,
					"min": 32.23,
					"secs": 14.0
				},
				{
					"animal": "Cow",
					"coins": 2523,
					"day": 3,
					"earned": 3833,
					"hoof": 47,
					"min": 32.55,
					"secs": 17.0
				},
				{
					"animal": "Cow",
					"coins": 3001,
					"day": 3,
					"earned": 4311,
					"hoof": 48,
					"min": 32.93,
					"secs": 20.0
				},
				{
					"animal": "Donkey",
					"coins": 3017,
					"day": 3,
					"earned": 4327,
					"hoof": 49,
					"min": 33.42,
					"secs": 27.6
				},
				{
					"animal": "Donkey",
					"coins": 3347,
					"day": 4,
					"earned": 4657,
					"hoof": 50,
					"min": 35.47,
					"secs": 30.6
				},
				{
					"animal": "Donkey",
					"coins": 3380,
					"day": 4,
					"earned": 4690,
					"hoof": 51,
					"min": 35.97,
					"secs": 27.6
				},
				{
					"animal": "Donkey",
					"coins": 3551,
					"day": 4,
					"earned": 4861,
					"hoof": 52,
					"min": 36.47,
					"secs": 27.6
				},
				{
					"animal": "Goat",
					"coins": 3716,
					"day": 4,
					"earned": 5026,
					"hoof": 53,
					"min": 36.84,
					"secs": 20.0
				},
				{
					"animal": "Goat",
					"coins": 3791,
					"day": 4,
					"earned": 5101,
					"hoof": 54,
					"min": 37.21,
					"secs": 20.0
				},
				{
					"animal": "Goat",
					"coins": 3847,
					"day": 4,
					"earned": 5157,
					"hoof": 55,
					"min": 37.53,
					"secs": 17.0
				},
				{
					"animal": "Goat",
					"coins": 4394,
					"day": 4,
					"earned": 5704,
					"hoof": 56,
					"min": 37.91,
					"secs": 20.0
				},
				{
					"animal": "Clydesdale",
					"coins": 4425,
					"day": 4,
					"earned": 5735,
					"hoof": 57,
					"min": 38.4,
					"secs": 27.6
				},
				{
					"animal": "Clydesdale",
					"coins": 4512,
					"day": 4,
					"earned": 5822,
					"hoof": 58,
					"min": 38.9,
					"secs": 27.6
				},
				{
					"animal": "Clydesdale",
					"coins": 4581,
					"day": 4,
					"earned": 5891,
					"hoof": 59,
					"min": 39.4,
					"secs": 27.6
				},
				{
					"animal": "Clydesdale",
					"coins": 4718,
					"day": 4,
					"earned": 6028,
					"hoof": 60,
					"min": 39.9,
					"secs": 27.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 4746,
					"day": 4,
					"earned": 6056,
					"hoof": 61,
					"min": 40.4,
					"secs": 27.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 4774,
					"day": 4,
					"earned": 6084,
					"hoof": 62,
					"min": 40.9,
					"secs": 27.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 4920,
					"day": 4,
					"earned": 6230,
					"hoof": 63,
					"min": 41.39,
					"secs": 27.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 4966,
					"day": 4,
					"earned": 6276,
					"hoof": 64,
					"min": 41.84,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 5013,
					"day": 4,
					"earned": 6323,
					"hoof": 65,
					"min": 42.29,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 5060,
					"day": 4,
					"earned": 6370,
					"hoof": 66,
					"min": 42.74,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 5100,
					"day": 4,
					"earned": 6410,
					"hoof": 67,
					"min": 43.24,
					"secs": 27.6
				},
				{
					"animal": "Clydesdale",
					"coins": 5292,
					"day": 4,
					"earned": 6602,
					"hoof": 68,
					"min": 43.74,
					"secs": 27.6
				},
				{
					"animal": "Clydesdale",
					"coins": 5443,
					"day": 4,
					"earned": 6753,
					"hoof": 69,
					"min": 44.28,
					"secs": 30.6
				},
				{
					"animal": "Clydesdale",
					"coins": 5598,
					"day": 5,
					"earned": 6908,
					"hoof": 70,
					"min": 46.28,
					"secs": 27.6
				}
			],
			"speed": 1.0,
			"spent": {
				"recipes": 210,
				"tools": 1140
			},
			"tools_at_end": {
				"hammer": 2,
				"hard": 2,
				"pick": 3,
				"trim": 2
			}
		},
		{
			"act_end": {
				"coins": 5668,
				"day": 6,
				"day_frac": 5.14,
				"earned": 6978,
				"hoof": 70,
				"hours": 0.98,
				"into_day": 0.14,
				"min": 58.72
			},
			"all_tools": {
				"coins": 2,
				"day": 3,
				"day_frac": 2.36,
				"earned": 1312,
				"hoof": 21,
				"hours": 0.47,
				"into_day": 0.36,
				"min": 27.96
			},
			"by_source": {
				"bonus": 473,
				"finds": 4641,
				"neat": 532,
				"pay": 1332
			},
			"days": [
				{
					"bonus": 20,
					"bought": [
						"Loop knife",
						"Hoof hardener",
						"Hoof rasp",
						"Driving hammer",
						"Cookie dough"
					],
					"day": 1,
					"earned": 301,
					"end_coins": 51,
					"finds": 181,
					"hooves": 7,
					"neat": 16,
					"partial": false,
					"pay": 84,
					"secs_per_hoof": 84.76,
					"start_coins": 40,
					"tools": {
						"hammer": 1,
						"hard": 1,
						"pick": 1,
						"trim": 1
					},
					"work_secs": 577.2
				},
				{
					"bonus": 54,
					"bought": [
						"Tough hoof balm",
						"Hoof knife",
						"Power nailer",
						"Electric trimmer",
						"Caramel swirl"
					],
					"day": 2,
					"earned": 763,
					"end_coins": 54,
					"finds": 547,
					"hooves": 10,
					"neat": 36,
					"partial": false,
					"pay": 126,
					"secs_per_hoof": 57.6,
					"start_coins": 51,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 2,
						"trim": 2
					},
					"work_secs": 553.02
				},
				{
					"bonus": 100,
					"bought": [
						"Hoof grinder"
					],
					"day": 3,
					"earned": 1535,
					"end_coins": 1289,
					"finds": 977,
					"hooves": 17,
					"neat": 156,
					"partial": false,
					"pay": 302,
					"secs_per_hoof": 33.3,
					"start_coins": 54,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 527.02
				},
				{
					"bonus": 152,
					"bought": [],
					"day": 4,
					"earned": 2332,
					"end_coins": 3621,
					"finds": 1638,
					"hooves": 18,
					"neat": 180,
					"partial": false,
					"pay": 362,
					"secs_per_hoof": 31.62,
					"start_coins": 1289,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 527.8
				},
				{
					"bonus": 147,
					"bought": [],
					"day": 5,
					"earned": 1741,
					"end_coins": 5362,
					"finds": 1056,
					"hooves": 16,
					"neat": 144,
					"partial": false,
					"pay": 394,
					"secs_per_hoof": 34.74,
					"start_coins": 3621,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 518.96
				},
				{
					"bonus": 0,
					"bought": [],
					"day": 6,
					"earned": 306,
					"end_coins": 5668,
					"finds": 242,
					"hooves": 2,
					"neat": 0,
					"partial": true,
					"pay": 64,
					"secs_per_hoof": 40.13,
					"start_coins": 5362,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 75.66
				}
			],
			"earned": 6978,
			"end_coins": 5668,
			"events": [
				{
					"coins": 12,
					"day": 1,
					"hoof": 1,
					"kind": "tool",
					"min": 1.91,
					"note": "$50",
					"what": "Loop knife"
				},
				{
					"coins": 30,
					"day": 1,
					"hoof": 3,
					"kind": "tool",
					"min": 4.98,
					"note": "$50",
					"what": "Hoof hardener"
				},
				{
					"coins": 13,
					"day": 1,
					"hoof": 4,
					"kind": "tool",
					"min": 6.74,
					"note": "$60",
					"what": "Hoof rasp"
				},
				{
					"coins": 163,
					"day": 1,
					"hoof": 6,
					"kind": "unlock",
					"min": 9.37,
					"note": "",
					"what": "Pony"
				},
				{
					"coins": 93,
					"day": 1,
					"hoof": 6,
					"kind": "tool",
					"min": 9.62,
					"note": "$70",
					"what": "Driving hammer"
				},
				{
					"coins": 51,
					"day": 1,
					"hoof": 7,
					"kind": "recipe",
					"min": 10.89,
					"note": "$60",
					"what": "Cookie dough"
				},
				{
					"coins": 89,
					"day": 2,
					"hoof": 9,
					"kind": "animal",
					"min": 13.56,
					"note": "unlocks at 6 hooves",
					"what": "Pony"
				},
				{
					"coins": 463,
					"day": 2,
					"hoof": 11,
					"kind": "tool",
					"min": 17.34,
					"note": "$120",
					"what": "Tough hoof balm"
				},
				{
					"coins": 313,
					"day": 2,
					"hoof": 11,
					"kind": "tool",
					"min": 17.59,
					"note": "$150",
					"what": "Hoof knife"
				},
				{
					"coins": 153,
					"day": 2,
					"hoof": 11,
					"kind": "tool",
					"min": 17.84,
					"note": "$160",
					"what": "Power nailer"
				},
				{
					"coins": 101,
					"day": 2,
					"hoof": 12,
					"kind": "tool",
					"min": 19.05,
					"note": "$180",
					"what": "Electric trimmer"
				},
				{
					"coins": 135,
					"day": 2,
					"hoof": 14,
					"kind": "unlock",
					"min": 20.65,
					"note": "",
					"what": "Donkey"
				},
				{
					"coins": 184,
					"day": 2,
					"hoof": 17,
					"kind": "animal",
					"min": 22.22,
					"note": "unlocks at 14 hooves",
					"what": "Donkey"
				},
				{
					"coins": 54,
					"day": 2,
					"hoof": 17,
					"kind": "recipe",
					"min": 22.99,
					"note": "$150",
					"what": "Caramel swirl"
				},
				{
					"coins": 2,
					"day": 3,
					"hoof": 21,
					"kind": "tool",
					"min": 27.96,
					"note": "$300",
					"what": "Hoof grinder"
				},
				{
					"coins": 35,
					"day": 3,
					"hoof": 22,
					"kind": "unlock",
					"min": 28.6,
					"note": "",
					"what": "Goat"
				},
				{
					"coins": 100,
					"day": 3,
					"hoof": 25,
					"kind": "animal",
					"min": 29.78,
					"note": "unlocks at 22 hooves",
					"what": "Goat"
				},
				{
					"coins": 1227,
					"day": 3,
					"hoof": 32,
					"kind": "unlock",
					"min": 32.99,
					"note": "",
					"what": "Draft Cross"
				},
				{
					"coins": 1227,
					"day": 3,
					"hoof": 33,
					"kind": "animal",
					"min": 33.03,
					"note": "unlocks at 32 hooves",
					"what": "Draft Cross"
				},
				{
					"coins": 1903,
					"day": 4,
					"hoof": 42,
					"kind": "unlock",
					"min": 40.14,
					"note": "",
					"what": "Cow"
				},
				{
					"coins": 2030,
					"day": 4,
					"hoof": 45,
					"kind": "animal",
					"min": 40.92,
					"note": "unlocks at 42 hooves",
					"what": "Cow"
				},
				{
					"coins": 3861,
					"day": 5,
					"hoof": 54,
					"kind": "unlock",
					"min": 47.57,
					"note": "",
					"what": "Clydesdale"
				},
				{
					"coins": 4464,
					"day": 5,
					"hoof": 57,
					"kind": "animal",
					"min": 48.48,
					"note": "unlocks at 54 hooves",
					"what": "Clydesdale"
				},
				{
					"coins": 5668,
					"day": 6,
					"hoof": 70,
					"kind": "end",
					"min": 58.72,
					"note": "",
					"what": "Act 1 ends (act 2's first animal arrives)"
				}
			],
			"find_pulled": 0.9,
			"first_hoof_secs": 99.84,
			"key": "slow",
			"label": "Slow player (hooves 30% slower)",
			"last_hoof_secs": 35.88,
			"recipes_at_end": {
				"caramel": true,
				"dough": true,
				"honey": false,
				"marsh": false
			},
			"seed": 86,
			"series": [
				{
					"coins": 40,
					"day": 1,
					"earned": 0,
					"hoof": 0,
					"min": 0.0
				},
				{
					"animal": "Quarter Horse",
					"coins": 62,
					"day": 1,
					"earned": 22,
					"hoof": 1,
					"min": 1.66,
					"secs": 99.84
				},
				{
					"bought": "Loop knife",
					"coins": 12,
					"day": 1,
					"earned": 22,
					"hoof": 1,
					"min": 1.91
				},
				{
					"animal": "Quarter Horse",
					"coins": 28,
					"day": 1,
					"earned": 38,
					"hoof": 2,
					"min": 3.29,
					"secs": 80.34
				},
				{
					"animal": "Quarter Horse",
					"coins": 80,
					"day": 1,
					"earned": 90,
					"hoof": 3,
					"min": 4.73,
					"secs": 84.24
				},
				{
					"bought": "Hoof hardener",
					"coins": 30,
					"day": 1,
					"earned": 90,
					"hoof": 3,
					"min": 4.98
				},
				{
					"animal": "Quarter Horse",
					"coins": 73,
					"day": 1,
					"earned": 133,
					"hoof": 4,
					"min": 6.49,
					"secs": 88.14
				},
				{
					"bought": "Hoof rasp",
					"coins": 13,
					"day": 1,
					"earned": 133,
					"hoof": 4,
					"min": 6.74
				},
				{
					"animal": "Quarter Horse",
					"coins": 27,
					"day": 1,
					"earned": 147,
					"hoof": 5,
					"min": 8.05,
					"secs": 76.44
				},
				{
					"animal": "Quarter Horse",
					"coins": 163,
					"day": 1,
					"earned": 283,
					"hoof": 6,
					"min": 9.37,
					"secs": 76.44
				},
				{
					"bought": "Driving hammer",
					"coins": 93,
					"day": 1,
					"earned": 283,
					"hoof": 6,
					"min": 9.62
				},
				{
					"animal": "Quarter Horse",
					"coins": 111,
					"day": 1,
					"earned": 301,
					"hoof": 7,
					"min": 10.85,
					"secs": 71.76
				},
				{
					"bought": "Cookie dough",
					"coins": 51,
					"day": 1,
					"earned": 301,
					"hoof": 7,
					"min": 10.89
				},
				{
					"animal": "Quarter Horse",
					"coins": 89,
					"day": 2,
					"earned": 339,
					"hoof": 8,
					"min": 13.52,
					"secs": 67.86
				},
				{
					"animal": "Pony",
					"coins": 101,
					"day": 2,
					"earned": 351,
					"hoof": 9,
					"min": 14.69,
					"secs": 67.86
				},
				{
					"animal": "Pony",
					"coins": 117,
					"day": 2,
					"earned": 367,
					"hoof": 10,
					"min": 15.86,
					"secs": 67.86
				},
				{
					"animal": "Pony",
					"coins": 583,
					"day": 2,
					"earned": 833,
					"hoof": 11,
					"min": 17.09,
					"secs": 71.76
				},
				{
					"bought": "Tough hoof balm",
					"coins": 463,
					"day": 2,
					"earned": 833,
					"hoof": 11,
					"min": 17.34
				},
				{
					"bought": "Hoof knife",
					"coins": 313,
					"day": 2,
					"earned": 833,
					"hoof": 11,
					"min": 17.59
				},
				{
					"bought": "Power nailer",
					"coins": 153,
					"day": 2,
					"earned": 833,
					"hoof": 11,
					"min": 17.84
				},
				{
					"animal": "Pony",
					"coins": 281,
					"day": 2,
					"earned": 961,
					"hoof": 12,
					"min": 18.8,
					"secs": 55.38
				},
				{
					"bought": "Electric trimmer",
					"coins": 101,
					"day": 2,
					"earned": 961,
					"hoof": 12,
					"min": 19.05
				},
				{
					"animal": "Pony",
					"coins": 119,
					"day": 2,
					"earned": 979,
					"hoof": 13,
					"min": 19.88,
					"secs": 47.58
				},
				{
					"animal": "Pony",
					"coins": 135,
					"day": 2,
					"earned": 995,
					"hoof": 14,
					"min": 20.65,
					"secs": 43.68
				},
				{
					"animal": "Pony",
					"coins": 151,
					"day": 2,
					"earned": 1011,
					"hoof": 15,
					"min": 21.42,
					"secs": 43.68
				},
				{
					"animal": "Pony",
					"coins": 184,
					"day": 2,
					"earned": 1044,
					"hoof": 16,
					"min": 22.18,
					"secs": 43.68
				},
				{
					"animal": "Donkey",
					"coins": 204,
					"day": 2,
					"earned": 1064,
					"hoof": 17,
					"min": 22.95,
					"secs": 43.68
				},
				{
					"bought": "Caramel swirl",
					"coins": 54,
					"day": 2,
					"earned": 1064,
					"hoof": 17,
					"min": 22.99
				},
				{
					"animal": "Donkey",
					"coins": 70,
					"day": 3,
					"earned": 1080,
					"hoof": 18,
					"min": 25.28,
					"secs": 47.58
				},
				{
					"animal": "Donkey",
					"coins": 98,
					"day": 3,
					"earned": 1108,
					"hoof": 19,
					"min": 26.05,
					"secs": 43.68
				},
				{
					"animal": "Donkey",
					"coins": 269,
					"day": 3,
					"earned": 1279,
					"hoof": 20,
					"min": 26.88,
					"secs": 47.58
				},
				{
					"animal": "Donkey",
					"coins": 302,
					"day": 3,
					"earned": 1312,
					"hoof": 21,
					"min": 27.71,
					"secs": 47.58
				},
				{
					"bought": "Hoof grinder",
					"coins": 2,
					"day": 3,
					"earned": 1312,
					"hoof": 21,
					"min": 27.96
				},
				{
					"animal": "Donkey",
					"coins": 35,
					"day": 3,
					"earned": 1345,
					"hoof": 22,
					"min": 28.6,
					"secs": 35.88
				},
				{
					"animal": "Donkey",
					"coins": 63,
					"day": 3,
					"earned": 1373,
					"hoof": 23,
					"min": 29.17,
					"secs": 31.98
				},
				{
					"animal": "Donkey",
					"coins": 100,
					"day": 3,
					"earned": 1410,
					"hoof": 24,
					"min": 29.74,
					"secs": 31.98
				},
				{
					"animal": "Goat",
					"coins": 255,
					"day": 3,
					"earned": 1565,
					"hoof": 25,
					"min": 30.21,
					"secs": 26.0
				},
				{
					"animal": "Goat",
					"coins": 420,
					"day": 3,
					"earned": 1730,
					"hoof": 26,
					"min": 30.68,
					"secs": 26.0
				},
				{
					"animal": "Goat",
					"coins": 750,
					"day": 3,
					"earned": 2060,
					"hoof": 27,
					"min": 31.09,
					"secs": 22.1
				},
				{
					"animal": "Goat",
					"coins": 807,
					"day": 3,
					"earned": 2117,
					"hoof": 28,
					"min": 31.43,
					"secs": 18.2
				},
				{
					"animal": "Goat",
					"coins": 920,
					"day": 3,
					"earned": 2230,
					"hoof": 29,
					"min": 31.84,
					"secs": 22.1
				},
				{
					"animal": "Goat",
					"coins": 1045,
					"day": 3,
					"earned": 2355,
					"hoof": 30,
					"min": 32.24,
					"secs": 22.1
				},
				{
					"animal": "Goat",
					"coins": 1170,
					"day": 3,
					"earned": 2480,
					"hoof": 31,
					"min": 32.65,
					"secs": 22.1
				},
				{
					"animal": "Goat",
					"coins": 1227,
					"day": 3,
					"earned": 2537,
					"hoof": 32,
					"min": 32.99,
					"secs": 18.2
				},
				{
					"animal": "Draft Cross",
					"coins": 1264,
					"day": 3,
					"earned": 2574,
					"hoof": 33,
					"min": 33.56,
					"secs": 31.98
				},
				{
					"animal": "Draft Cross",
					"coins": 1289,
					"day": 3,
					"earned": 2599,
					"hoof": 34,
					"min": 34.14,
					"secs": 31.98
				},
				{
					"animal": "Draft Cross",
					"coins": 1328,
					"day": 4,
					"earned": 2638,
					"hoof": 35,
					"min": 36.27,
					"secs": 35.88
				},
				{
					"animal": "Draft Cross",
					"coins": 1402,
					"day": 4,
					"earned": 2712,
					"hoof": 36,
					"min": 36.84,
					"secs": 31.98
				},
				{
					"animal": "Donkey",
					"coins": 1430,
					"day": 4,
					"earned": 2740,
					"hoof": 37,
					"min": 37.41,
					"secs": 31.98
				},
				{
					"animal": "Donkey",
					"coins": 1444,
					"day": 4,
					"earned": 2754,
					"hoof": 38,
					"min": 37.99,
					"secs": 31.98
				},
				{
					"animal": "Donkey",
					"coins": 1572,
					"day": 4,
					"earned": 2882,
					"hoof": 39,
					"min": 38.69,
					"secs": 39.78
				},
				{
					"animal": "Donkey",
					"coins": 1723,
					"day": 4,
					"earned": 3033,
					"hoof": 40,
					"min": 39.39,
					"secs": 39.78
				},
				{
					"animal": "Goat",
					"coins": 1753,
					"day": 4,
					"earned": 3063,
					"hoof": 41,
					"min": 39.73,
					"secs": 18.2
				},
				{
					"animal": "Goat",
					"coins": 1903,
					"day": 4,
					"earned": 3213,
					"hoof": 42,
					"min": 40.14,
					"secs": 22.1
				},
				{
					"animal": "Goat",
					"coins": 1933,
					"day": 4,
					"earned": 3243,
					"hoof": 43,
					"min": 40.48,
					"secs": 18.2
				},
				{
					"animal": "Goat",
					"coins": 2030,
					"day": 4,
					"earned": 3340,
					"hoof": 44,
					"min": 40.89,
					"secs": 22.1
				},
				{
					"animal": "Cow",
					"coins": 2521,
					"day": 4,
					"earned": 3831,
					"hoof": 45,
					"min": 41.29,
					"secs": 22.1
				},
				{
					"animal": "Cow",
					"coins": 2562,
					"day": 4,
					"earned": 3872,
					"hoof": 46,
					"min": 41.63,
					"secs": 18.2
				},
				{
					"animal": "Cow",
					"coins": 2593,
					"day": 4,
					"earned": 3903,
					"hoof": 47,
					"min": 42.04,
					"secs": 22.1
				},
				{
					"animal": "Cow",
					"coins": 3071,
					"day": 4,
					"earned": 4381,
					"hoof": 48,
					"min": 42.51,
					"secs": 26.0
				},
				{
					"animal": "Donkey",
					"coins": 3087,
					"day": 4,
					"earned": 4397,
					"hoof": 49,
					"min": 43.15,
					"secs": 35.88
				},
				{
					"animal": "Donkey",
					"coins": 3417,
					"day": 4,
					"earned": 4727,
					"hoof": 50,
					"min": 43.85,
					"secs": 39.78
				},
				{
					"animal": "Donkey",
					"coins": 3450,
					"day": 4,
					"earned": 4760,
					"hoof": 51,
					"min": 44.49,
					"secs": 35.88
				},
				{
					"animal": "Donkey",
					"coins": 3621,
					"day": 4,
					"earned": 4931,
					"hoof": 52,
					"min": 45.12,
					"secs": 35.88
				},
				{
					"animal": "Goat",
					"coins": 3786,
					"day": 5,
					"earned": 5096,
					"hoof": 53,
					"min": 47.09,
					"secs": 26.0
				},
				{
					"animal": "Goat",
					"coins": 3861,
					"day": 5,
					"earned": 5171,
					"hoof": 54,
					"min": 47.57,
					"secs": 26.0
				},
				{
					"animal": "Goat",
					"coins": 3917,
					"day": 5,
					"earned": 5227,
					"hoof": 55,
					"min": 47.97,
					"secs": 22.1
				},
				{
					"animal": "Goat",
					"coins": 4464,
					"day": 5,
					"earned": 5774,
					"hoof": 56,
					"min": 48.44,
					"secs": 26.0
				},
				{
					"animal": "Clydesdale",
					"coins": 4495,
					"day": 5,
					"earned": 5805,
					"hoof": 57,
					"min": 49.08,
					"secs": 35.88
				},
				{
					"animal": "Clydesdale",
					"coins": 4582,
					"day": 5,
					"earned": 5892,
					"hoof": 58,
					"min": 49.72,
					"secs": 35.88
				},
				{
					"animal": "Clydesdale",
					"coins": 4651,
					"day": 5,
					"earned": 5961,
					"hoof": 59,
					"min": 50.35,
					"secs": 35.88
				},
				{
					"animal": "Clydesdale",
					"coins": 4788,
					"day": 5,
					"earned": 6098,
					"hoof": 60,
					"min": 50.99,
					"secs": 35.88
				},
				{
					"animal": "Quarter Horse",
					"coins": 4816,
					"day": 5,
					"earned": 6126,
					"hoof": 61,
					"min": 51.63,
					"secs": 35.88
				},
				{
					"animal": "Quarter Horse",
					"coins": 4844,
					"day": 5,
					"earned": 6154,
					"hoof": 62,
					"min": 52.26,
					"secs": 35.88
				},
				{
					"animal": "Quarter Horse",
					"coins": 4990,
					"day": 5,
					"earned": 6300,
					"hoof": 63,
					"min": 52.9,
					"secs": 35.88
				},
				{
					"animal": "Quarter Horse",
					"coins": 5036,
					"day": 5,
					"earned": 6346,
					"hoof": 64,
					"min": 53.47,
					"secs": 31.98
				},
				{
					"animal": "Clydesdale",
					"coins": 5083,
					"day": 5,
					"earned": 6393,
					"hoof": 65,
					"min": 54.04,
					"secs": 31.98
				},
				{
					"animal": "Clydesdale",
					"coins": 5130,
					"day": 5,
					"earned": 6440,
					"hoof": 66,
					"min": 54.61,
					"secs": 31.98
				},
				{
					"animal": "Clydesdale",
					"coins": 5170,
					"day": 5,
					"earned": 6480,
					"hoof": 67,
					"min": 55.25,
					"secs": 35.88
				},
				{
					"animal": "Clydesdale",
					"coins": 5362,
					"day": 5,
					"earned": 6672,
					"hoof": 68,
					"min": 55.89,
					"secs": 35.88
				},
				{
					"animal": "Clydesdale",
					"coins": 5513,
					"day": 6,
					"earned": 6823,
					"hoof": 69,
					"min": 58.09,
					"secs": 39.78
				},
				{
					"animal": "Clydesdale",
					"coins": 5668,
					"day": 6,
					"earned": 6978,
					"hoof": 70,
					"min": 58.72,
					"secs": 35.88
				}
			],
			"speed": 1.3,
			"spent": {
				"recipes": 210,
				"tools": 1140
			},
			"tools_at_end": {
				"hammer": 2,
				"hard": 2,
				"pick": 3,
				"trim": 2
			}
		},
		{
			"act_end": {
				"coins": 827,
				"day": 6,
				"day_frac": 5.29,
				"earned": 2137,
				"hoof": 70,
				"hours": 0.98,
				"into_day": 0.29,
				"min": 58.54
			},
			"all_tools": {
				"coins": 27,
				"day": 5,
				"day_frac": 4.4,
				"earned": 1337,
				"hoof": 52,
				"hours": 0.82,
				"into_day": 0.4,
				"min": 48.97
			},
			"by_source": {
				"bonus": 467,
				"finds": 0,
				"neat": 384,
				"pay": 1286
			},
			"days": [
				{
					"bonus": 40,
					"bought": [
						"Loop knife",
						"Hoof hardener",
						"Hoof rasp"
					],
					"day": 1,
					"earned": 166,
					"end_coins": 46,
					"finds": 0,
					"hooves": 9,
					"neat": 20,
					"partial": false,
					"pay": 106,
					"secs_per_hoof": 63.77,
					"start_coins": 40,
					"tools": {
						"hammer": 0,
						"hard": 1,
						"pick": 1,
						"trim": 1
					},
					"work_secs": 553.2
				},
				{
					"bonus": 34,
					"bought": [
						"Driving hammer",
						"Tough hoof balm"
					],
					"day": 2,
					"earned": 164,
					"end_coins": 20,
					"finds": 0,
					"hooves": 10,
					"neat": 20,
					"partial": false,
					"pay": 110,
					"secs_per_hoof": 55.22,
					"start_coins": 46,
					"tools": {
						"hammer": 1,
						"hard": 2,
						"pick": 1,
						"trim": 1
					},
					"work_secs": 529.2
				},
				{
					"bonus": 73,
					"bought": [
						"Hoof knife",
						"Cookie dough"
					],
					"day": 3,
					"earned": 265,
					"end_coins": 75,
					"finds": 0,
					"hooves": 12,
					"neat": 32,
					"partial": false,
					"pay": 160,
					"secs_per_hoof": 45.27,
					"start_coins": 20,
					"tools": {
						"hammer": 1,
						"hard": 2,
						"pick": 2,
						"trim": 1
					},
					"work_secs": 515.6
				},
				{
					"bonus": 111,
					"bought": [
						"Power nailer",
						"Electric trimmer",
						"Caramel swirl"
					],
					"day": 4,
					"earned": 454,
					"end_coins": 39,
					"finds": 0,
					"hooves": 14,
					"neat": 48,
					"partial": false,
					"pay": 295,
					"secs_per_hoof": 39.77,
					"start_coins": 75,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 2,
						"trim": 2
					},
					"work_secs": 524.6
				},
				{
					"bonus": 189,
					"bought": [
						"Hoof grinder"
					],
					"day": 5,
					"earned": 884,
					"end_coins": 623,
					"finds": 0,
					"hooves": 19,
					"neat": 204,
					"partial": false,
					"pay": 491,
					"secs_per_hoof": 28.54,
					"start_coins": 39,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 498.6
				},
				{
					"bonus": 20,
					"bought": [],
					"day": 6,
					"earned": 204,
					"end_coins": 827,
					"finds": 0,
					"hooves": 6,
					"neat": 60,
					"partial": true,
					"pay": 124,
					"secs_per_hoof": 26.9,
					"start_coins": 623,
					"tools": {
						"hammer": 2,
						"hard": 2,
						"pick": 3,
						"trim": 2
					},
					"work_secs": 147.6
				}
			],
			"earned": 2137,
			"end_coins": 827,
			"events": [
				{
					"coins": 2,
					"day": 1,
					"hoof": 1,
					"kind": "tool",
					"min": 1.43,
					"note": "$50",
					"what": "Loop knife"
				},
				{
					"coins": 16,
					"day": 1,
					"hoof": 4,
					"kind": "tool",
					"min": 4.89,
					"note": "$50",
					"what": "Hoof hardener"
				},
				{
					"coins": 44,
					"day": 1,
					"hoof": 6,
					"kind": "unlock",
					"min": 7.02,
					"note": "",
					"what": "Pony"
				},
				{
					"coins": 0,
					"day": 1,
					"hoof": 7,
					"kind": "tool",
					"min": 8.34,
					"note": "$60",
					"what": "Hoof rasp"
				},
				{
					"coins": 36,
					"day": 1,
					"hoof": 9,
					"kind": "animal",
					"min": 9.35,
					"note": "unlocks at 6 hooves",
					"what": "Pony"
				},
				{
					"coins": 4,
					"day": 2,
					"hoof": 11,
					"kind": "tool",
					"min": 13.96,
					"note": "$70",
					"what": "Driving hammer"
				},
				{
					"coins": 54,
					"day": 2,
					"hoof": 14,
					"kind": "unlock",
					"min": 16.69,
					"note": "",
					"what": "Donkey"
				},
				{
					"coins": 94,
					"day": 2,
					"hoof": 17,
					"kind": "animal",
					"min": 18.54,
					"note": "unlocks at 14 hooves",
					"what": "Donkey"
				},
				{
					"coins": 6,
					"day": 2,
					"hoof": 18,
					"kind": "tool",
					"min": 20.57,
					"note": "$120",
					"what": "Tough hoof balm"
				},
				{
					"coins": 83,
					"day": 3,
					"hoof": 22,
					"kind": "unlock",
					"min": 25.71,
					"note": "",
					"what": "Goat"
				},
				{
					"coins": 142,
					"day": 3,
					"hoof": 25,
					"kind": "animal",
					"min": 27.56,
					"note": "unlocks at 22 hooves",
					"what": "Goat"
				},
				{
					"coins": 12,
					"day": 3,
					"hoof": 25,
					"kind": "tool",
					"min": 28.44,
					"note": "$150",
					"what": "Hoof knife"
				},
				{
					"coins": 75,
					"day": 3,
					"hoof": 31,
					"kind": "recipe",
					"min": 32.32,
					"note": "$60",
					"what": "Cookie dough"
				},
				{
					"coins": 108,
					"day": 4,
					"hoof": 32,
					"kind": "unlock",
					"min": 34.54,
					"note": "",
					"what": "Draft Cross"
				},
				{
					"coins": 108,
					"day": 4,
					"hoof": 33,
					"kind": "animal",
					"min": 34.58,
					"note": "unlocks at 32 hooves",
					"what": "Draft Cross"
				},
				{
					"coins": 2,
					"day": 4,
					"hoof": 34,
					"kind": "tool",
					"min": 36.31,
					"note": "$160",
					"what": "Power nailer"
				},
				{
					"coins": 3,
					"day": 4,
					"hoof": 40,
					"kind": "tool",
					"min": 40.75,
					"note": "$180",
					"what": "Electric trimmer"
				},
				{
					"coins": 61,
					"day": 4,
					"hoof": 42,
					"kind": "unlock",
					"min": 41.95,
					"note": "",
					"what": "Cow"
				},
				{
					"coins": 156,
					"day": 4,
					"hoof": 45,
					"kind": "animal",
					"min": 43.18,
					"note": "unlocks at 42 hooves",
					"what": "Cow"
				},
				{
					"coins": 39,
					"day": 4,
					"hoof": 45,
					"kind": "recipe",
					"min": 43.6,
					"note": "$150",
					"what": "Caramel swirl"
				},
				{
					"coins": 27,
					"day": 5,
					"hoof": 52,
					"kind": "tool",
					"min": 48.97,
					"note": "$300",
					"what": "Hoof grinder"
				},
				{
					"coins": 101,
					"day": 5,
					"hoof": 54,
					"kind": "unlock",
					"min": 49.87,
					"note": "",
					"what": "Clydesdale"
				},
				{
					"coins": 212,
					"day": 5,
					"hoof": 57,
					"kind": "animal",
					"min": 50.8,
					"note": "unlocks at 54 hooves",
					"what": "Clydesdale"
				},
				{
					"coins": 827,
					"day": 6,
					"hoof": 70,
					"kind": "end",
					"min": 58.54,
					"note": "",
					"what": "Act 1 ends (act 2's first animal arrives)"
				}
			],
			"find_pulled": 0.0,
			"first_hoof_secs": 70.8,
			"key": "nofinds",
			"label": "Steady player, no finds",
			"last_hoof_secs": 24.6,
			"recipes_at_end": {
				"caramel": true,
				"dough": true,
				"honey": false,
				"marsh": false
			},
			"seed": 86,
			"series": [
				{
					"coins": 40,
					"day": 1,
					"earned": 0,
					"hoof": 0,
					"min": 0.0
				},
				{
					"animal": "Quarter Horse",
					"coins": 52,
					"day": 1,
					"earned": 12,
					"hoof": 1,
					"min": 1.18,
					"secs": 70.8
				},
				{
					"bought": "Loop knife",
					"coins": 2,
					"day": 1,
					"earned": 12,
					"hoof": 1,
					"min": 1.43
				},
				{
					"animal": "Quarter Horse",
					"coins": 18,
					"day": 1,
					"earned": 28,
					"hoof": 2,
					"min": 2.5,
					"secs": 61.8
				},
				{
					"animal": "Quarter Horse",
					"coins": 30,
					"day": 1,
					"earned": 40,
					"hoof": 3,
					"min": 3.57,
					"secs": 61.8
				},
				{
					"animal": "Quarter Horse",
					"coins": 66,
					"day": 1,
					"earned": 76,
					"hoof": 4,
					"min": 4.64,
					"secs": 61.8
				},
				{
					"bought": "Hoof hardener",
					"coins": 16,
					"day": 1,
					"earned": 76,
					"hoof": 4,
					"min": 4.89
				},
				{
					"animal": "Quarter Horse",
					"coins": 28,
					"day": 1,
					"earned": 88,
					"hoof": 5,
					"min": 5.95,
					"secs": 61.8
				},
				{
					"animal": "Quarter Horse",
					"coins": 44,
					"day": 1,
					"earned": 104,
					"hoof": 6,
					"min": 7.02,
					"secs": 61.8
				},
				{
					"animal": "Quarter Horse",
					"coins": 60,
					"day": 1,
					"earned": 120,
					"hoof": 7,
					"min": 8.09,
					"secs": 61.8
				},
				{
					"bought": "Hoof rasp",
					"coins": 0,
					"day": 1,
					"earned": 120,
					"hoof": 7,
					"min": 8.34
				},
				{
					"animal": "Quarter Horse",
					"coins": 36,
					"day": 1,
					"earned": 156,
					"hoof": 8,
					"min": 9.31,
					"secs": 55.8
				},
				{
					"animal": "Pony",
					"coins": 46,
					"day": 1,
					"earned": 166,
					"hoof": 9,
					"min": 10.28,
					"secs": 55.8
				},
				{
					"animal": "Pony",
					"coins": 60,
					"day": 2,
					"earned": 180,
					"hoof": 10,
					"min": 12.75,
					"secs": 55.8
				},
				{
					"animal": "Pony",
					"coins": 74,
					"day": 2,
					"earned": 194,
					"hoof": 11,
					"min": 13.71,
					"secs": 55.8
				},
				{
					"bought": "Driving hammer",
					"coins": 4,
					"day": 2,
					"earned": 194,
					"hoof": 11,
					"min": 13.96
				},
				{
					"animal": "Pony",
					"coins": 30,
					"day": 2,
					"earned": 220,
					"hoof": 12,
					"min": 14.87,
					"secs": 52.2
				},
				{
					"animal": "Pony",
					"coins": 40,
					"day": 2,
					"earned": 230,
					"hoof": 13,
					"min": 15.78,
					"secs": 52.2
				},
				{
					"animal": "Pony",
					"coins": 54,
					"day": 2,
					"earned": 244,
					"hoof": 14,
					"min": 16.69,
					"secs": 52.2
				},
				{
					"animal": "Pony",
					"coins": 68,
					"day": 2,
					"earned": 258,
					"hoof": 15,
					"min": 17.6,
					"secs": 52.2
				},
				{
					"animal": "Pony",
					"coins": 94,
					"day": 2,
					"earned": 284,
					"hoof": 16,
					"min": 18.5,
					"secs": 52.2
				},
				{
					"animal": "Donkey",
					"coins": 108,
					"day": 2,
					"earned": 298,
					"hoof": 17,
					"min": 19.41,
					"secs": 52.2
				},
				{
					"animal": "Donkey",
					"coins": 126,
					"day": 2,
					"earned": 316,
					"hoof": 18,
					"min": 20.32,
					"secs": 52.2
				},
				{
					"bought": "Tough hoof balm",
					"coins": 6,
					"day": 2,
					"earned": 316,
					"hoof": 18,
					"min": 20.57
				},
				{
					"animal": "Donkey",
					"coins": 20,
					"day": 2,
					"earned": 330,
					"hoof": 19,
					"min": 21.48,
					"secs": 52.2
				},
				{
					"animal": "Donkey",
					"coins": 57,
					"day": 3,
					"earned": 367,
					"hoof": 20,
					"min": 23.89,
					"secs": 52.2
				},
				{
					"animal": "Donkey",
					"coins": 71,
					"day": 3,
					"earned": 381,
					"hoof": 21,
					"min": 24.8,
					"secs": 52.2
				},
				{
					"animal": "Donkey",
					"coins": 83,
					"day": 3,
					"earned": 393,
					"hoof": 22,
					"min": 25.71,
					"secs": 52.2
				},
				{
					"animal": "Donkey",
					"coins": 101,
					"day": 3,
					"earned": 411,
					"hoof": 23,
					"min": 26.61,
					"secs": 52.2
				},
				{
					"animal": "Donkey",
					"coins": 142,
					"day": 3,
					"earned": 452,
					"hoof": 24,
					"min": 27.52,
					"secs": 52.2
				},
				{
					"animal": "Goat",
					"coins": 162,
					"day": 3,
					"earned": 472,
					"hoof": 25,
					"min": 28.19,
					"secs": 38.0
				},
				{
					"bought": "Hoof knife",
					"coins": 12,
					"day": 3,
					"earned": 472,
					"hoof": 25,
					"min": 28.44
				},
				{
					"animal": "Goat",
					"coins": 32,
					"day": 3,
					"earned": 492,
					"hoof": 26,
					"min": 28.96,
					"secs": 29.0
				},
				{
					"animal": "Goat",
					"coins": 46,
					"day": 3,
					"earned": 506,
					"hoof": 27,
					"min": 29.49,
					"secs": 29.0
				},
				{
					"animal": "Goat",
					"coins": 93,
					"day": 3,
					"earned": 553,
					"hoof": 28,
					"min": 30.01,
					"secs": 29.0
				},
				{
					"animal": "Pony",
					"coins": 107,
					"day": 3,
					"earned": 567,
					"hoof": 29,
					"min": 30.77,
					"secs": 43.2
				},
				{
					"animal": "Pony",
					"coins": 121,
					"day": 3,
					"earned": 581,
					"hoof": 30,
					"min": 31.53,
					"secs": 43.2
				},
				{
					"animal": "Pony",
					"coins": 135,
					"day": 3,
					"earned": 595,
					"hoof": 31,
					"min": 32.28,
					"secs": 43.2
				},
				{
					"bought": "Cookie dough",
					"coins": 75,
					"day": 3,
					"earned": 595,
					"hoof": 31,
					"min": 32.32
				},
				{
					"animal": "Pony",
					"coins": 108,
					"day": 4,
					"earned": 628,
					"hoof": 32,
					"min": 34.54,
					"secs": 43.2
				},
				{
					"animal": "Draft Cross",
					"coins": 133,
					"day": 4,
					"earned": 653,
					"hoof": 33,
					"min": 35.3,
					"secs": 43.2
				},
				{
					"animal": "Draft Cross",
					"coins": 162,
					"day": 4,
					"earned": 682,
					"hoof": 34,
					"min": 36.06,
					"secs": 43.2
				},
				{
					"bought": "Power nailer",
					"coins": 2,
					"day": 4,
					"earned": 682,
					"hoof": 34,
					"min": 36.31
				},
				{
					"animal": "Draft Cross",
					"coins": 31,
					"day": 4,
					"earned": 711,
					"hoof": 35,
					"min": 37.01,
					"secs": 39.6
				},
				{
					"animal": "Draft Cross",
					"coins": 97,
					"day": 4,
					"earned": 777,
					"hoof": 36,
					"min": 37.71,
					"secs": 39.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 109,
					"day": 4,
					"earned": 789,
					"hoof": 37,
					"min": 38.4,
					"secs": 39.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 127,
					"day": 4,
					"earned": 807,
					"hoof": 38,
					"min": 39.1,
					"secs": 39.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 145,
					"day": 4,
					"earned": 825,
					"hoof": 39,
					"min": 39.8,
					"secs": 39.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 183,
					"day": 4,
					"earned": 863,
					"hoof": 40,
					"min": 40.5,
					"secs": 39.6
				},
				{
					"bought": "Electric trimmer",
					"coins": 3,
					"day": 4,
					"earned": 863,
					"hoof": 40,
					"min": 40.75
				},
				{
					"animal": "Draft Cross",
					"coins": 32,
					"day": 4,
					"earned": 892,
					"hoof": 41,
					"min": 41.35,
					"secs": 33.6
				},
				{
					"animal": "Draft Cross",
					"coins": 61,
					"day": 4,
					"earned": 921,
					"hoof": 42,
					"min": 41.95,
					"secs": 33.6
				},
				{
					"animal": "Draft Cross",
					"coins": 90,
					"day": 4,
					"earned": 950,
					"hoof": 43,
					"min": 42.54,
					"secs": 33.6
				},
				{
					"animal": "Draft Cross",
					"coins": 156,
					"day": 4,
					"earned": 1016,
					"hoof": 44,
					"min": 43.14,
					"secs": 33.6
				},
				{
					"animal": "Cow",
					"coins": 189,
					"day": 4,
					"earned": 1049,
					"hoof": 45,
					"min": 43.56,
					"secs": 23.0
				},
				{
					"bought": "Caramel swirl",
					"coins": 39,
					"day": 4,
					"earned": 1049,
					"hoof": 45,
					"min": 43.6
				},
				{
					"animal": "Cow",
					"coins": 68,
					"day": 5,
					"earned": 1078,
					"hoof": 46,
					"min": 45.49,
					"secs": 23.0
				},
				{
					"animal": "Cow",
					"coins": 109,
					"day": 5,
					"earned": 1119,
					"hoof": 47,
					"min": 45.91,
					"secs": 23.0
				},
				{
					"animal": "Cow",
					"coins": 192,
					"day": 5,
					"earned": 1202,
					"hoof": 48,
					"min": 46.33,
					"secs": 23.0
				},
				{
					"animal": "Donkey",
					"coins": 220,
					"day": 5,
					"earned": 1230,
					"hoof": 49,
					"min": 46.93,
					"secs": 33.6
				},
				{
					"animal": "Donkey",
					"coins": 248,
					"day": 5,
					"earned": 1258,
					"hoof": 50,
					"min": 47.53,
					"secs": 33.6
				},
				{
					"animal": "Donkey",
					"coins": 276,
					"day": 5,
					"earned": 1286,
					"hoof": 51,
					"min": 48.12,
					"secs": 33.6
				},
				{
					"animal": "Donkey",
					"coins": 327,
					"day": 5,
					"earned": 1337,
					"hoof": 52,
					"min": 48.72,
					"secs": 33.6
				},
				{
					"bought": "Hoof grinder",
					"coins": 27,
					"day": 5,
					"earned": 1337,
					"hoof": 52,
					"min": 48.97
				},
				{
					"animal": "Draft Cross",
					"coins": 64,
					"day": 5,
					"earned": 1374,
					"hoof": 53,
					"min": 49.42,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 101,
					"day": 5,
					"earned": 1411,
					"hoof": 54,
					"min": 49.87,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 138,
					"day": 5,
					"earned": 1448,
					"hoof": 55,
					"min": 50.32,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 212,
					"day": 5,
					"earned": 1522,
					"hoof": 56,
					"min": 50.77,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 259,
					"day": 5,
					"earned": 1569,
					"hoof": 57,
					"min": 51.21,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 306,
					"day": 5,
					"earned": 1616,
					"hoof": 58,
					"min": 51.66,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 353,
					"day": 5,
					"earned": 1663,
					"hoof": 59,
					"min": 52.11,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 450,
					"day": 5,
					"earned": 1760,
					"hoof": 60,
					"min": 52.56,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 475,
					"day": 5,
					"earned": 1785,
					"hoof": 61,
					"min": 53.01,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 512,
					"day": 5,
					"earned": 1822,
					"hoof": 62,
					"min": 53.46,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 549,
					"day": 5,
					"earned": 1859,
					"hoof": 63,
					"min": 53.9,
					"secs": 24.6
				},
				{
					"animal": "Draft Cross",
					"coins": 623,
					"day": 5,
					"earned": 1933,
					"hoof": 64,
					"min": 54.35,
					"secs": 24.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 649,
					"day": 6,
					"earned": 1959,
					"hoof": 65,
					"min": 56.3,
					"secs": 24.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 675,
					"day": 6,
					"earned": 1985,
					"hoof": 66,
					"min": 56.75,
					"secs": 24.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 701,
					"day": 6,
					"earned": 2011,
					"hoof": 67,
					"min": 57.2,
					"secs": 24.6
				},
				{
					"animal": "Quarter Horse",
					"coins": 733,
					"day": 6,
					"earned": 2043,
					"hoof": 68,
					"min": 57.65,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 780,
					"day": 6,
					"earned": 2090,
					"hoof": 69,
					"min": 58.09,
					"secs": 24.6
				},
				{
					"animal": "Clydesdale",
					"coins": 827,
					"day": 6,
					"earned": 2137,
					"hoof": 70,
					"min": 58.54,
					"secs": 24.6
				}
			],
			"speed": 1.0,
			"spent": {
				"recipes": 210,
				"tools": 1140
			},
			"tools_at_end": {
				"hammer": 2,
				"hard": 2,
				"pick": 3,
				"trim": 2
			}
		}
	],
	"shift_len": 540.0,
	"spread": {
		"nofinds": {
			"all_tools_day": {
				"max": 4.62,
				"median": 3.98,
				"min": 3.8,
				"p10": 3.88,
				"p90": 4.36
			},
			"days": {
				"max": 5.29,
				"median": 4.96,
				"min": 4.64,
				"p10": 4.83,
				"p90": 5.2
			},
			"hours": {
				"max": 0.98,
				"median": 0.91,
				"min": 0.86,
				"p10": 0.89,
				"p90": 0.96
			},
			"runs": 300
		},
		"slow": {
			"all_tools_day": {
				"max": 3.95,
				"median": 1.79,
				"min": 0.41,
				"p10": 1.0,
				"p90": 2.58
			},
			"days": {
				"max": 6.14,
				"median": 5.09,
				"min": 4.38,
				"p10": 4.74,
				"p90": 5.48
			},
			"hours": {
				"max": 1.16,
				"median": 0.96,
				"min": 0.81,
				"p10": 0.87,
				"p90": 1.02
			},
			"runs": 300
		},
		"steady": {
			"all_tools_day": {
				"max": 3.22,
				"median": 1.42,
				"min": 0.32,
				"p10": 0.79,
				"p90": 2.0
			},
			"days": {
				"max": 4.85,
				"median": 4.05,
				"min": 3.45,
				"p10": 3.76,
				"p90": 4.35
			},
			"hours": {
				"max": 0.9,
				"median": 0.76,
				"min": 0.64,
				"p10": 0.69,
				"p90": 0.81
			},
			"runs": 300
		}
	},
	"target": {
		"days": "1–7",
		"earned": 1500,
		"hooves": 70,
		"hooves_per_shift": "6 → 14",
		"hours": 1.2,
		"pay": "$12 → $30",
		"secs_per_hoof": "75 → 35",
		"shed": 1300
	}
};
