package capsule

const Message = "svca-inescapavel wasm capsule ready"

func Info() map[string]any {
	return map[string]any{
		"name":    "svca-inescapavel",
		"message": Message,
		"version": 1,
	}
}
