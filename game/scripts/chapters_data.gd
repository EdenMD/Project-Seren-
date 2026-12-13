extends RefCounted
## Story data: chapters and their events. The Orchestrator reads this.
## weight = how much the event adds to the chapter's donut progress (chapter total = 100).
## type: still (story pictures) | explore (third person) | battle (first person)

const CHAPTERS := [
	{
		"id": "ch1", "number": 1, "title": "THE FIRST WAR", "locked": false,
		"synopsis": "2189. A normal day ends in fire. Eight years later, Seren wakes in a body that is not hers, and a war she does not understand is already at the door.",
		"card": "chapter/chapter_01_card.webp", "banner": "chapter/chapter_01_banner.webp",
		"events": [
			{"id": "prologue", "name": "A Normal Day", "type": "explore", "weight": 9, "segments": [
				{"kind": "still", "story": "prologue_a"}, {"kind": "play", "level": "street_walk"}, {"kind": "still", "story": "prologue_b"}]},
			{"id": "l01", "name": "The Impossible Promise", "type": "still", "weight": 7, "segments": [{"kind": "still", "story": "l01"}]},
			{"id": "l02", "name": "Project Genesis", "type": "explore", "weight": 8, "segments": [{"kind": "still", "story": "l02"}]},
			{"id": "l03", "name": "The Second Body", "type": "explore", "weight": 8, "segments": [{"kind": "still", "story": "l03"}]},
			{"id": "l04", "name": "The Awakening", "type": "explore", "weight": 10, "segments": [{"kind": "still", "story": "l04"}]},
			{"id": "l05", "name": "A Different Life", "type": "explore", "weight": 8},
			{"id": "l06", "name": "The Military Interest", "type": "battle", "weight": 9},
			{"id": "l07", "name": "The First Contact", "type": "battle", "weight": 10},
			{"id": "l08", "name": "The Hidden Signal", "type": "explore", "weight": 9},
			{"id": "l09", "name": "The City Under Siege", "type": "battle", "weight": 11},
			{"id": "l10", "name": "The Genesis Protocol", "type": "battle", "weight": 11},
		],
	},
	{"id": "ch2", "number": 2, "title": "CLASSIFIED", "locked": true, "synopsis": "", "card": "chapter/chapter_locked_card.webp", "banner": "", "events": []},
	{"id": "ch3", "number": 3, "title": "CLASSIFIED", "locked": true, "synopsis": "", "card": "chapter/chapter_locked_card.webp", "banner": "", "events": []},
]


static func get_chapter(id: String) -> Dictionary:
	for c in CHAPTERS:
		if c["id"] == id:
			return c
	return {}


static func progress(ch: Dictionary, done: Dictionary) -> float:
	var total := 0.0
	var got := 0.0
	for e in ch.get("events", []):
		total += float(e["weight"])
		if done.has(e["id"]):
			got += float(e["weight"])
	return got / total if total > 0.0 else 0.0
