extends RefCounted
const PINE := preload("res://environments/pine_ridge.tres")
const TIDE := preload("res://environments/tidebreak_docks.tres")
const EMBER := preload("res://environments/ember_canyon.tres")
const NEON := preload("res://environments/neon_exchange.tres")
const SUNCREST := preload("res://environments/suncrest_resort.tres")
const BLOSSOM := preload("res://environments/blossom_park.tres")
const GLACIER := preload("res://environments/glacier_point.tres")
const DEFAULT := "pine_ridge"
const PLAYABLE := ["pine_ridge", "tidebreak_docks", "ember_canyon", "suncrest_resort", "blossom_park", "glacier_point", "neon_exchange"]
const KNOWN := PLAYABLE
static func definition(id := DEFAULT) -> Resource:
	return {"pine_ridge": PINE, "tidebreak_docks": TIDE, "ember_canyon": EMBER, "neon_exchange": NEON, "suncrest_resort": SUNCREST, "blossom_park": BLOSSOM, "glacier_point": GLACIER}.get(id, PINE)
static func clean(id: String) -> String: return id if id in PLAYABLE else DEFAULT
