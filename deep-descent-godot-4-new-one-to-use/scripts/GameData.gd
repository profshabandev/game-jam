extends Node

# ─── Level Definitions ────────────────────────────────────────────────────────
const LEVEL_DATA = [
	{
		"name": "Surface Layer", "bg_top": Color(0.04, 0.10, 0.18), "bg_bot": Color(0.05, 0.15, 0.25),
		"species": "Jellyfish", "color": Color(0.63, 0.94, 1.0), "shape": "jelly",
		"count": 3, "hp": 2, "spd": 0.8, "dmg": 8, "score": 10,
		"ability": "", "hint": ""
	},
	{
		"name": "Coral Zone", "bg_top": Color(0.04, 0.13, 0.13), "bg_bot": Color(0.04, 0.19, 0.19),
		"species": "Barracuda", "color": Color(1.0, 0.67, 0.0), "shape": "fish",
		"count": 4, "hp": 3, "spd": 1.5, "dmg": 12, "score": 15,
		"ability": "invert", "hint": "⚠ BARRACUDA INK SPRAY — Inverts your controls!"
	},
	{
		"name": "Kelp Forest", "bg_top": Color(0.02, 0.10, 0.06), "bg_bot": Color(0.02, 0.16, 0.09),
		"species": "Moray Eel", "color": Color(0.25, 1.0, 0.50), "shape": "eel",
		"count": 4, "hp": 4, "spd": 1.2, "dmg": 15, "score": 20,
		"ability": "laser_split", "hint": "⚠ MORAY EEL — Laser stuns + splits into 3 on death!"
	},
	{
		"name": "Sandy Shelf", "bg_top": Color(0.10, 0.08, 0.0), "bg_bot": Color(0.16, 0.13, 0.0),
		"species": "Stingray", "color": Color(1.0, 0.80, 0.27), "shape": "ray",
		"count": 5, "hp": 3, "spd": 1.8, "dmg": 18, "score": 25,
		"ability": "freeze", "hint": "⚠ STINGRAY PULSE — Freezes your movement!"
	},
	{
		"name": "Rocky Ledge", "bg_top": Color(0.10, 0.04, 0.04), "bg_bot": Color(0.16, 0.06, 0.06),
		"species": "Shark", "color": Color(0.53, 0.53, 0.80), "shape": "shark",
		"count": 3, "hp": 6, "spd": 2.0, "dmg": 25, "score": 40,
		"ability": "charge", "hint": "⚠ SHARK — Dashes straight at you at full speed!"
	},
	{
		"name": "Twilight Zone", "bg_top": Color(0.04, 0.04, 0.13), "bg_bot": Color(0.02, 0.02, 0.08),
		"species": "Giant Squid", "color": Color(0.80, 0.27, 1.0), "shape": "squid",
		"count": 4, "hp": 7, "spd": 1.6, "dmg": 22, "score": 50,
		"ability": "ink_blind", "hint": "⚠ SQUID INK — Blinds your entire screen!"
	},
	{
		"name": "Biolum. Cloud", "bg_top": Color(0.0, 0.0, 0.13), "bg_bot": Color(0.0, 0.0, 0.10),
		"species": "Anglerfish", "color": Color(1.0, 0.40, 0.0), "shape": "angler",
		"count": 5, "hp": 5, "spd": 1.4, "dmg": 20, "score": 55,
		"ability": "pull", "hint": "⚠ ANGLERFISH LURE — Magnetically pulls you in!"
	},
	{
		"name": "Hydro Vent Field", "bg_top": Color(0.10, 0.02, 0.0), "bg_bot": Color(0.07, 0.01, 0.0),
		"species": "Vent Worm", "color": Color(1.0, 0.20, 0.0), "shape": "worm",
		"count": 6, "hp": 4, "spd": 2.2, "dmg": 18, "score": 60,
		"ability": "acid", "hint": "⚠ VENT WORM ACID POOL — Burns your HP continuously!"
	},
	{
		"name": "Abyssal Plain", "bg_top": Color(0.0, 0.0, 0.0), "bg_bot": Color(0.03, 0.0, 0.03),
		"species": "Gulper Eel", "color": Color(0.60, 0.0, 1.0), "shape": "eel",
		"count": 5, "hp": 8, "spd": 1.9, "dmg": 28, "score": 70,
		"ability": "swallow", "hint": "⚠ GULPER EEL — Swallows bullets & grows stronger!"
	},
	{
		"name": "Dead Zone", "bg_top": Color(0.02, 0.02, 0.02), "bg_bot": Color(0.04, 0.0, 0.03),
		"species": "Zombie Fish", "color": Color(0.27, 1.0, 0.27), "shape": "zombie",
		"count": 6, "hp": 6, "spd": 2.4, "dmg": 30, "score": 80,
		"ability": "reanimate", "hint": "⚠ ZOMBIE FISH — Reanimates with half HP once on death!"
	},
	{
		"name": "Crystal Caves", "bg_top": Color(0.0, 0.04, 0.10), "bg_bot": Color(0.0, 0.02, 0.10),
		"species": "Crystal Drake", "color": Color(0.0, 1.0, 1.0), "shape": "drake",
		"count": 5, "hp": 10, "spd": 2.2, "dmg": 32, "score": 100,
		"ability": "crystal", "hint": "⚠ CRYSTAL DRAKE — Reflects your bullets back at you!"
	},
	{
		"name": "Shadow Realm", "bg_top": Color(0.0, 0.0, 0.0), "bg_bot": Color(0.01, 0.0, 0.01),
		"species": "Shadow Leech", "color": Color(1.0, 0.0, 0.67), "shape": "leech",
		"count": 7, "hp": 8, "spd": 2.6, "dmg": 28, "score": 110,
		"ability": "drain", "hint": "⚠ SHADOW LEECH — Drains HP directly, bypasses shields!"
	},
	{
		"name": "Magma Trench", "bg_top": Color(0.10, 0.0, 0.0), "bg_bot": Color(0.04, 0.0, 0.0),
		"species": "Lava Wyrm", "color": Color(1.0, 0.27, 0.0), "shape": "wyrm",
		"count": 6, "hp": 12, "spd": 2.0, "dmg": 35, "score": 130,
		"ability": "firewall", "hint": "⚠ LAVA WYRM — Spawns massive fire wall damage zones!"
	},
	{
		"name": "Primordial Abyss", "bg_top": Color(0.0, 0.0, 0.0), "bg_bot": Color(0.0, 0.0, 0.04),
		"species": "Elder Horror", "color": Color(1.0, 0.0, 1.0), "shape": "horror",
		"count": 6, "hp": 15, "spd": 2.4, "dmg": 40, "score": 160,
		"ability": "tentacle_grab", "hint": "⚠ ELDER HORROR — Tentacle grabs slow you to a crawl!"
	},
	{
		"name": "THE CORE", "bg_top": Color(0.04, 0.0, 0.0), "bg_bot": Color(0.0, 0.0, 0.0),
		"species": "VOID ENTITY", "color": Color(1.0, 1.0, 1.0), "shape": "void",
		"count": 5, "hp": 20, "spd": 2.8, "dmg": 50, "score": 200,
		"ability": "void_curse", "hint": "⚠ VOID ENTITY — Curses + fully reverses your gravity!"
	},
]

# Shared game state
var current_level: int = 0
var score: int = 0
var hp: float = 100.0
var depth: int = 0
