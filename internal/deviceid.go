package internal

import "strings"

// deviceIDVersionMarker carries a device identifier in the comment part of an
// SSH client version string, for example:
//
//	SSH-2.0-v2.8.1-android_arm64 rsshid=R58M123456A
//
// The SSH version string format allows a comment after a space. This avoids
// changing the SSH username, which is used as a hostname/alias elsewhere.
const deviceIDVersionMarker = " rsshid="

// AddDeviceIDToVersion appends a sanitised device identifier to an SSH client
// version string. If deviceID is empty, version is returned unchanged.
func AddDeviceIDToVersion(version, deviceID string) string {
	deviceID = SanitiseDeviceID(deviceID)
	if deviceID == "" {
		return version
	}

	// Do not append the marker twice if a version string already contains one.
	version = StripDeviceIDFromVersion(version)
	if version == "" {
		return ""
	}

	return version + deviceIDVersionMarker + deviceID
}

// DeviceIDFromVersion extracts the device identifier from an SSH client
// version string. It returns an empty string when no marker is present.
func DeviceIDFromVersion(version []byte) string {
	return DeviceIDFromVersionString(string(version))
}

// DeviceIDFromVersionString extracts the device identifier from an SSH client
// version string. It returns an empty string when no marker is present.
func DeviceIDFromVersionString(version string) string {
	i := strings.LastIndex(version, deviceIDVersionMarker)
	if i < 0 {
		return ""
	}

	id := version[i+len(deviceIDVersionMarker):]
	if j := strings.IndexAny(id, " \t"); j >= 0 {
		id = id[:j]
	}

	return SanitiseDeviceID(id)
}

// StripDeviceIDFromVersion removes the device identifier marker from an SSH
// client version string, leaving the original version comment behind.
func StripDeviceIDFromVersion(version string) string {
	if i := strings.LastIndex(version, deviceIDVersionMarker); i >= 0 {
		return version[:i]
	}
	return version
}

// SanitiseDeviceID keeps identifiers safe for use in SSH version strings and
// server-side maps. Device serial numbers are normally alphanumeric, but some
// vendors include other punctuation.
func SanitiseDeviceID(deviceID string) string {
	deviceID = strings.TrimSpace(deviceID)
	if deviceID == "" {
		return ""
	}

	var b strings.Builder
	b.Grow(len(deviceID))
	for i := 0; i < len(deviceID); i++ {
		c := deviceID[i]
		switch {
		case c >= 'a' && c <= 'z':
			b.WriteByte(c)
		case c >= 'A' && c <= 'Z':
			b.WriteByte(c)
		case c >= '0' && c <= '9':
			b.WriteByte(c)
		case c == '-', c == '_', c == '.':
			b.WriteByte(c)
		default:
			b.WriteByte('-')
		}
	}

	out := strings.Trim(b.String(), "-.")
	if len(out) > 64 {
		out = out[:64]
	}

	return out
}
