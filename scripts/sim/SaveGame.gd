extends RefCounted
class_name SaveGame

const SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 1


static func save_campaign(campaign: CampaignState, path: String = SAVE_PATH) -> bool:
	if campaign == null:
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(campaign.to_dict(), "\t"))
	return true


static func load_campaign(campaign: CampaignState, path: String = SAVE_PATH) -> bool:
	if campaign == null or not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	return campaign.load_from_dict(parsed)
