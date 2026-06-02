//go:build js && wasm

package main

import (
	"syscall/js"

	"github.com/matverse/svca-inescapavel/internal/capsule"
)

func capsuleInfo(this js.Value, args []js.Value) any {
	return capsule.Info()
}

func main() {
	js.Global().Set("svcaInescapavelInfo", js.FuncOf(capsuleInfo))
	select {}
}
