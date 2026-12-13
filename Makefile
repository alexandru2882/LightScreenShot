# Thin wrapper around scripts/ (plan §7.2). Configuration comes from the environment:
#   SIGN_MODE=adhoc|selfsigned|developer-id  SIGN_IDENTITY=...  NOTARY_PROFILE=...  INSTALL_DIR=...
# Example: SIGN_MODE=adhoc make build sign install

.PHONY: test coverage check build sign notarize dmg install dist reset-tcc icon
.NOTPARALLEL:                     # dist steps must run in order, also under make -j

test:      ; ./scripts/test.sh
coverage:  ; ./scripts/coverage.sh
check:     ; ./scripts/check-offline.sh
build:     ; ./scripts/build.sh
sign:      ; ./scripts/sign.sh
notarize:  ; ./scripts/notarize.sh app
dmg:       ; ./scripts/package-dmg.sh
install:   ; ./scripts/install.sh
reset-tcc: ; ./scripts/reset-tcc.sh
icon:      ; ./scripts/generate-icon.sh

dist:
	./scripts/check-offline.sh
	./scripts/coverage.sh
	./scripts/build.sh
	./scripts/sign.sh
	./scripts/notarize.sh app
	./scripts/package-dmg.sh
	./scripts/notarize.sh dmg
