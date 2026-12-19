.PHONY: validate patch context

validate:
	./scripts/validate_translations.py

patch:
	./scripts/build_localized_app.sh /Applications/EasyFind.app
	./scripts/build_patch_release.sh

context:
	./scripts/build_localized_app.sh /Applications/EasyFind.app
	./scripts/build_direct_release.sh
	./scripts/build_context_release.sh
