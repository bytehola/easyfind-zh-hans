.PHONY: validate patch

validate:
	./scripts/validate_translations.py

patch:
	./scripts/build_localized_app.sh /Applications/EasyFind.app
	./scripts/build_patch_release.sh
