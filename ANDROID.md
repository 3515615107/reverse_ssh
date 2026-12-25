# Android arm64-v8a build

This fork adds baked client settings and supports building the RSSH client and
server for Android arm64-v8a.

No prebuilt binaries are published: a built client contains the server address,
server fingerprint and client private key that were baked into it at compile
time. Reproduce the build locally with your own server address and keys.

## Prerequisites

- Go 1.27.x (the module requires Go 1.27.3 or newer)
- Android NDK r30 (adjust `ANDROID_NDK` if needed)
- Android API 21 or newer
- `git`, `make`, `ssh-keygen`

## Complete build script

The commands below assume the repository is at `~/reverse_ssh`.

```sh
set -e
cd ~/reverse_ssh

# ---------------------------------------------------------------------------
# Toolchain
# ---------------------------------------------------------------------------
export PATH=/usr/local/go/bin:$PATH
export ANDROID_NDK="${ANDROID_NDK:-$HOME/android-ndk-r30}"
export ANDROID_API=21
export ANDROID_CC="$ANDROID_NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android${ANDROID_API}-clang"
export CC="$ANDROID_CC"
export CXX="${ANDROID_CC}++"
export GOOS=android
export GOARCH=arm64
export CGO_ENABLED=1

# ---------------------------------------------------------------------------
# Server and client keys
# ---------------------------------------------------------------------------
mkdir -p data

test -f data/id_ed25519 || ssh-keygen -t ed25519 -N "" -f data/id_ed25519
test -f data/authorized_keys || cp data/id_ed25519.pub data/authorized_keys

test -f data/client_key || ssh-keygen -t ed25519 -N "" -f data/client_key
cp data/client_key.pub data/authorized_controllee_keys
cp data/client_key internal/client/keys/private_key
ssh-keygen -y -f internal/client/keys/private_key > internal/client/keys/private_key.pub

# ---------------------------------------------------------------------------
# Host server binary used only to print the server fingerprint
# ---------------------------------------------------------------------------
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
  go build -trimpath -o /tmp/rssh-server-host ./cmd/server

RSSH_FINGERPRINT=$(/tmp/rssh-server-host --datadir ./data --fingerprint 2>/dev/null)
echo "server fingerprint: $RSSH_FINGERPRINT"

# ---------------------------------------------------------------------------
# Android server (arm64-v8a)
# ---------------------------------------------------------------------------
make android_arm64_server

# ---------------------------------------------------------------------------
# Android client (arm64-v8a)
# ---------------------------------------------------------------------------
# Change these for your deployment. The client embeds both values.
RSSH_HOMESERVER="your.server.example:6008"
RSSH_CONNECT_TIMEOUT=0
RSSH_PROCESS_NAME=kdmflush

# Optional: add RSSH_FOREGROUND=true to the make command to keep it in foreground.
# </dev/null prevents the existing-key prompt in the Makefile from waiting.
make android_arm64_client \
  RSSH_HOMESERVER="$RSSH_HOMESERVER" \
  RSSH_FINGERPRINT="$RSSH_FINGERPRINT" \
  RSSH_CONNECT_TIMEOUT="$RSSH_CONNECT_TIMEOUT" \
  RSSH_PROCESS_NAME="$RSSH_PROCESS_NAME" </dev/null

# ---------------------------------------------------------------------------
# Verify
# ---------------------------------------------------------------------------
file bin/android/arm64-v8a/client bin/android/arm64-v8a/server
readelf --dyn-syms --wide bin/android/arm64-v8a/client | grep getaddrinfo
go version -m bin/android/arm64-v8a/client | grep -E 'GOOS|GOARCH|CGO_ENABLED'
go version -m bin/android/arm64-v8a/server | grep -E 'GOOS|GOARCH|CGO_ENABLED'
```

## Why CGO is required

With `GOOS=android` and `CGO_ENABLED=1`, Go uses the cgo resolver, which calls
bionic `getaddrinfo`. Android routes that through `dnsproxyd`, so the client does
not need `/etc/resolv.conf`, which does not exist on Android.

Do not use `-tags netgo` and do not set `GODEBUG=netdns=go`; either forces the
pure Go resolver and breaks DNS on Android.

## Android device ID

Android clients read `ro.serialno` with:

```sh
getprop ro.serialno
```

If that property is empty or `unknown`, the client falls back to
`ro.boot.serialno`. The value is sent to the server as an SSH version-string
comment:

```text
SSH-2.0-<version>-android_arm64 rsshid=<serial>
```

The server uses it as the first column in `ls`. Reconnecting with the same
serial keeps the same ID; a stale connection with that ID is replaced. If the
serial cannot be read, the server falls back to its original random
per-connection ID.

Do not use the same serial on two simultaneously connected devices: the second
connection replaces the first because both have the same server-side ID.

## Deploy the Android server

The server data directory is `data/`. It is gitignored and must be deployed with
the server, but must not be committed to the repository or published.

```sh
adb push bin/android/arm64-v8a/server /data/local/tmp/rssh-server
adb push data /data/local/tmp/data
adb shell chmod 755 /data/local/tmp/rssh-server

# Verify the fingerprint on the device
adb shell /data/local/tmp/rssh-server --datadir /data/local/tmp/data --fingerprint

# Run the server
adb shell /data/local/tmp/rssh-server --datadir /data/local/tmp/data 0.0.0.0:6008
```

## Run the Android client

```sh
adb push bin/android/arm64-v8a/client /data/local/tmp/kdmflush
adb shell chmod 755 /data/local/tmp/kdmflush
adb shell /data/local/tmp/kdmflush
```

Use `--foreground --log-level INFO` for debugging:

```sh
adb shell /data/local/tmp/kdmflush --foreground --log-level INFO
```
