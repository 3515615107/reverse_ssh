#!/bin/sh
cd "$(dirname "$(realpath "$0")")"
exec ./bin/server-$(uname -m) --datadir ./data :6008
# # connect
# ssh -i data/id_ed25519 -o "ProxyCommand=ssh -i data/id_ed25519 -W %h:%p -p 6008 root@localhost" <hostname>
