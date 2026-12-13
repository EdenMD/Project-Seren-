# Sample content manifest, used when Content.MANIFEST_URL is empty.
# The real one is a JSON file with the same shape (see docs/CONTENT_HOSTING.md).
const DATA = {
	"version": 1,
	"events": [
		{
			"id": "ev_dawnbreak", "title": "OPERATION DAWNBREAK", "subtitle": "Hold the line until first light",
			"description": "Eidolon's machines are sweeping the outer districts. Complete the mission, post your best score and climb the world ranking.",
			"image": "res://art/menu/event_dawnbreak.webp",
			"start": "2020-01-01T00:00:00", "end": "2099-12-31T00:00:00",
			"reward_credits": 500, "reward_shards": 25, "leaderboard_url": "", "mission_ready": false,
			"sample_scores": [
				{"name": "Kestrel", "score": 48200}, {"name": "Nova_7", "score": 45110}, {"name": "IronLily", "score": 43950},
				{"name": "Vanta", "score": 40220}, {"name": "Ghostline", "score": 38800}, {"name": "Halcyon", "score": 35470},
				{"name": "Rook", "score": 31200}, {"name": "Mira", "score": 28990}
			]
		},
		{
			"id": "ev_signalhunt", "title": "SIGNAL HUNT", "subtitle": "Track the hidden transmitter",
			"description": "A rogue signal is hiding in the old comms district. Find it before the timer runs out.",
			"image": "res://art/menu/event_signalhunt.webp",
			"start": "2020-01-01T00:00:00", "end": "2099-12-31T00:00:00",
			"reward_credits": 300, "reward_shards": 10, "leaderboard_url": "", "mission_ready": false,
			"sample_scores": [
				{"name": "Pixel", "score": 9200}, {"name": "Orbit", "score": 8450}, {"name": "Sable", "score": 7100}
			]
		}
		,{
			"id": "ev_ironveil", "title": "IRON VEIL", "subtitle": "Break the machine blockade",
			"description": "A blockade of Eidolon units has sealed the east gate. Punch through it as fast as you can.",
			"image": "res://art/menu/event_template.webp",
			"start": "2020-01-01T00:00:00", "end": "2099-12-31T00:00:00",
			"reward_credits": 400, "reward_shards": 15, "leaderboard_url": "", "mission_ready": false,
			"sample_scores": [{"name": "Atlas", "score": 22100}, {"name": "Wren", "score": 19800}]
		},
		{
			"id": "ev_nightwatch", "title": "NIGHT WATCH", "subtitle": "Survive until sunrise",
			"description": "Defend the relay tower through the night. Every wave is harder than the last.",
			"image": "res://art/menu/event_template.webp",
			"start": "2020-01-01T00:00:00", "end": "2099-12-31T00:00:00",
			"reward_credits": 600, "reward_shards": 30, "leaderboard_url": "", "mission_ready": false,
			"sample_scores": [{"name": "Lumen", "score": 61000}, {"name": "Drift", "score": 57300}]
		}
	],
	"chapters": [
		{"id": "ch2", "title": "CLASSIFIED", "size_mb": 0, "url": "", "sha256": ""},
		{"id": "ch3", "title": "CLASSIFIED", "size_mb": 0, "url": "", "sha256": ""}
	]
}
