ifdef RSSH_HOMESERVER
	LDFLAGS += -X main.destination=$(RSSH_HOMESERVER)
endif

ifdef RSSH_FINGERPRINT
	LDFLAGS += -X main.fingerprint=$(RSSH_FINGERPRINT)
endif

ifdef RSSH_PROXY
	LDFLAGS += -X main.proxy=$(RSSH_PROXY)
endif

ifdef IGNORE
	LDFLAGS += -X main.ignoreInput=$(IGNORE)
endif

ifdef RSSH_CONNECT_TIMEOUT
	LDFLAGS += -X main.bakedConnectTimeout=$(RSSH_CONNECT_TIMEOUT)
endif

ifdef RSSH_PROCESS_NAME
	LDFLAGS += -X main.bakedProcessName=$(RSSH_PROCESS_NAME)
endif

ifdef RSSH_FOREGROUND
	LDFLAGS += -X main.bakedForeground=$(RSSH_FOREGROUND)
endif

ifndef CGO_ENABLED
	export CGO_ENABLED=0
endif

# Deployment-specific values are supplied at build time. Do not commit real
# values, for example:
#   make client RSSH_HOMESERVER=host:port RSSH_FINGERPRINT=<64-hex>

BUILD_FLAGS := -trimpath

# Name artifacts after their architecture, e.g. client-x86_64 / server-aarch64.
GOARCH ?= $(shell go env GOHOSTARCH)
ARCH_SUFFIX := $(if $(filter amd64,$(GOARCH)),x86_64,$(if $(filter arm64,$(GOARCH)),aarch64,$(GOARCH)))

BIN_DIR := bin
CLIENT := $(BIN_DIR)/client-$(ARCH_SUFFIX)
SERVER := $(BIN_DIR)/server-$(ARCH_SUFFIX)
CLIENT_X86_64 := $(BIN_DIR)/client-x86_64
SERVER_X86_64 := $(BIN_DIR)/server-x86_64
CLIENT_AARCH64 := $(BIN_DIR)/client-aarch64
SERVER_AARCH64 := $(BIN_DIR)/server-aarch64

LDFLAGS += -X 'github.com/NHAS/reverse_ssh/internal.Version=$(shell git describe --tags)'

LDFLAGS_RELEASE = $(LDFLAGS) -s -w

debug: .generate_keys
	mkdir -p $(BIN_DIR)
	go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS)" -o $(CLIENT) ./cmd/client
	go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS)" -o $(SERVER) ./cmd/server
	GOOS=windows GOARCH=amd64 go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(CLIENT_X86_64).exe ./cmd/client
	GOOS=windows GOARCH=amd64 go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(SERVER_X86_64).exe ./cmd/server

release: .generate_keys 
	mkdir -p $(BIN_DIR)
	go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(CLIENT) ./cmd/client
	go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(SERVER) ./cmd/server
	GOOS=windows GOARCH=amd64 go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(CLIENT_X86_64).exe ./cmd/client
	GOOS=windows GOARCH=amd64 go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(SERVER_X86_64).exe ./cmd/server

e2e: .generate_keys
	go build -ldflags="github.com/NHAS/reverse_ssh/e2e.Version=$(shell git describe --tags)" -o e2e ./...
	cp internal/client/keys/private_key.pub e2e/authorized_controllee_keys

client: .generate_keys
	mkdir -p $(BIN_DIR)
	go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(CLIENT) ./cmd/client

client_dll: .generate_keys
	test -n "$(RSSH_HOMESERVER)" # Shared objects cannot take arguments, so must have a callback server baked in (define RSSH_HOMESERVER)
	CGO_ENABLED=1 go build $(BUILD_FLAGS) -tags=cshared -buildmode=c-shared -ldflags="$(LDFLAGS_RELEASE)" -o bin/client.dll ./cmd/client

server:
	mkdir -p $(BIN_DIR)
	go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(SERVER) ./cmd/server

# Statically linked Linux arm64 builds (no CGO, no external libc dependency)
arm64_static: client_arm64_static server_arm64_static

client_arm64_static: .generate_keys
	mkdir -p $(BIN_DIR)
	CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(CLIENT_AARCH64) ./cmd/client

server_arm64_static:
	mkdir -p $(BIN_DIR)
	CGO_ENABLED=0 GOOS=linux GOARCH=arm64 go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o $(SERVER_AARCH64) ./cmd/server

# Android arm64-v8a builds (require an Android NDK CC, see ANDROID.md)
android_arm64: android_arm64_client android_arm64_server

android_arm64_client: .generate_keys
	mkdir -p bin/android/arm64-v8a
	CGO_ENABLED=1 GOOS=android GOARCH=arm64 go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o bin/android/arm64-v8a/client ./cmd/client

android_arm64_server:
	mkdir -p bin/android/arm64-v8a
	CGO_ENABLED=1 GOOS=android GOARCH=arm64 go build $(BUILD_FLAGS) -ldflags="$(LDFLAGS_RELEASE)" -o bin/android/arm64-v8a/server ./cmd/server

.generate_keys:
	mkdir -p bin
# Supress errors if user doesn't overwrite existing key
	ssh-keygen -t ed25519 -N '' -C '' -f internal/client/keys/private_key || true
# Avoid duplicate entries
	touch bin/authorized_controllee_keys
	@grep -q "$$(cat internal/client/keys/private_key.pub)" bin/authorized_controllee_keys || cat internal/client/keys/private_key.pub >> bin/authorized_controllee_keys

.PHONY: clean distclean arm64_static client_arm64_static server_arm64_static android_arm64 android_arm64_client android_arm64_server

clean:
	rm -rf bin

distclean: clean
	rm -f internal/client/keys/private_key internal/client/keys/private_key.pub
	rm -f cmd/server/id_ed25519 cmd/server/__debug_bin.exe cmd/client/__debug_bin.exe
	rm -rf e2e/e2e e2e/server e2e/client e2e/authorized_keys e2e/authorized_controllee_keys e2e/cache e2e/data.db e2e/downloads e2e/id_e2e e2e/id_ed25519 e2e/keys e2e/watch.log
	@echo "distclean: local deployment data under data/ was left untouched"
