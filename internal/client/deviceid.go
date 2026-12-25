package client

import (
	"os/exec"
	"runtime"
	"strings"
)

// getDeviceID returns a stable identifier for the current Android device.
// On non-Android platforms it returns an empty string so the server keeps
// using its random per-connection identifier.
func getDeviceID() string {
	if runtime.GOOS != "android" {
		return ""
	}

	// ro.serialno is the normal Android serial number property. Some devices
	// restrict it, so fall back to the boot serial property.
	for _, prop := range []string{"ro.serialno", "ro.boot.serialno"} {
		for _, getprop := range []string{"/system/bin/getprop", "getprop"} {
			out, err := exec.Command(getprop, prop).Output()
			if err != nil {
				continue
			}

			serial := strings.TrimSpace(string(out))
			if serial == "" || strings.EqualFold(serial, "unknown") {
				continue
			}

			return serial
		}
	}

	return ""
}
