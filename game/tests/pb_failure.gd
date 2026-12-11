extends "res://scripts/main.gd"
var reject_save = true
func _save_sprint_preferences(candidate: ConfigFile) -> Error:
 return ERR_FILE_CANT_WRITE if reject_save else super._save_sprint_preferences(candidate)
