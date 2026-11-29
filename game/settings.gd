extends Node

const mind_url := "http://127.0.0.1:11434"
const MIND_MODELS := ["qwen3:4b", "qwen3:8b", "hf.co/unsloth/Qwen3.6-35B-A3B-GGUF:UD-Q2_K_XL"]
var mind_model := "qwen3:4b"
var mind_enabled := true

func _ready() -> void:
	var selected := OS.get_environment("MIDHEARTH_DIALOGUE_MODEL")
	if selected in MIND_MODELS:
		mind_model = selected
