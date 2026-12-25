package internal

import (
	"strings"
	"testing"
)

func TestDeviceIDVersionRoundTrip(t *testing.T) {
	version := "SSH-2.0-v2.8.1-android_arm64"
	deviceID := "R58M123456A"

	withID := AddDeviceIDToVersion(version, deviceID)
	want := "SSH-2.0-v2.8.1-android_arm64 rsshid=R58M123456A"
	if withID != want {
		t.Fatalf("AddDeviceIDToVersion() = %q, want %q", withID, want)
	}

	if got := DeviceIDFromVersionString(withID); got != deviceID {
		t.Fatalf("DeviceIDFromVersionString() = %q, want %q", got, deviceID)
	}

	if got := StripDeviceIDFromVersion(withID); got != version {
		t.Fatalf("StripDeviceIDFromVersion() = %q, want %q", got, version)
	}
}

func TestDeviceIDVersionNoMarker(t *testing.T) {
	version := "SSH-2.0-v2.8.1-linux_amd64"

	if got := DeviceIDFromVersionString(version); got != "" {
		t.Fatalf("DeviceIDFromVersionString() = %q, want empty", got)
	}

	if got := StripDeviceIDFromVersion(version); got != version {
		t.Fatalf("StripDeviceIDFromVersion() = %q, want %q", got, version)
	}
}

func TestDeviceIDVersionDoesNotDuplicateMarker(t *testing.T) {
	version := "SSH-2.0-v2.8.1-android_arm64"
	once := AddDeviceIDToVersion(version, "SERIAL1")
	twice := AddDeviceIDToVersion(once, "SERIAL2")

	if strings.Count(twice, deviceIDVersionMarker) != 1 {
		t.Fatalf("marker appears %d times in %q", strings.Count(twice, deviceIDVersionMarker), twice)
	}

	if got := DeviceIDFromVersionString(twice); got != "SERIAL2" {
		t.Fatalf("DeviceIDFromVersionString() = %q, want SERIAL2", got)
	}
}

func TestDeviceIDVersionEmptyID(t *testing.T) {
	version := "SSH-2.0-v2.8.1-android_arm64"
	if got := AddDeviceIDToVersion(version, "   "); got != version {
		t.Fatalf("AddDeviceIDToVersion() = %q, want %q", got, version)
	}
}

func TestSanitiseDeviceID(t *testing.T) {
	tests := []struct {
		in   string
		want string
	}{
		{"  R58M123456A  ", "R58M123456A"},
		{"R58/M123 456A", "R58-M123-456A"},
		{"AB:CD_EF.GH", "AB-CD_EF.GH"},
		{"..--", ""},
		{strings.Repeat("A", 100), strings.Repeat("A", 64)},
	}

	for _, tt := range tests {
		if got := SanitiseDeviceID(tt.in); got != tt.want {
			t.Errorf("SanitiseDeviceID(%q) = %q, want %q", tt.in, got, tt.want)
		}
	}
}
