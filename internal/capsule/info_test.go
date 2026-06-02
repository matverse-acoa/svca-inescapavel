package capsule

import "testing"

func TestInfo(t *testing.T) {
	info := Info()
	if info["name"] != "svca-inescapavel" {
		t.Fatalf("unexpected name: %v", info["name"])
	}
	if info["message"] != Message {
		t.Fatalf("unexpected message: %v", info["message"])
	}
	if info["version"] != 1 {
		t.Fatalf("unexpected version: %v", info["version"])
	}
}
