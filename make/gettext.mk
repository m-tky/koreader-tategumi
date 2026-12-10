PHONY += mo mo-clean po pot

SELF := $(lastword $(MAKEFILE_LIST))

DOMAIN = koreader
TEMPLATE_DIR = l10n/templates
MSGFMT_BIN = msgfmt
MSGCAT_BIN = msgcat
XGETTEXT_BIN = xgettext

PO_FILES = $(wildcard l10n/*/*.po)
MO_FILES = $(PO_FILES:%.po=%.mo)
FORK_MO_FILES = $(filter $(MO_FILES),$(patsubst translations/%.po,l10n/%/$(DOMAIN).mo,$(wildcard translations/*.po)))
FORK_MO_MARKERS = $(wildcard l10n/*/.fork-overlay.mo)
APPLIED_FORK_MO_FILES = $(patsubst l10n/%/.fork-overlay.mo,l10n/%/$(DOMAIN).mo,$(FORK_MO_MARKERS))

# Force a rebuild when an overlay is added or removed, even if the POs are older than the MO.
CHANGED_FORK_MO_FILES = $(filter-out $(APPLIED_FORK_MO_FILES),$(FORK_MO_FILES)) $(filter-out $(FORK_MO_FILES),$(APPLIED_FORK_MO_FILES))

# Keep upstream translations first; the fork catalog fills in missing translations.
l10n/%/$(DOMAIN).mo: l10n/%/$(DOMAIN).po translations/%.po
	@set -e; \
	tmp=$$(mktemp -d "$(@D)/.fork-overlay.XXXXXXXX"); \
	trap 'rm -rf "$$tmp"' EXIT; \
	$(MSGCAT_BIN) --use-first "$<" "translations/$*.po" -o "$$tmp/merged.po"; \
	$(MSGFMT_BIN) --no-hash -o "$$tmp/catalog.mo" "$$tmp/merged.po"; \
	touch "$(@D)/.fork-overlay.mo"; \
	mv -f "$$tmp/catalog.mo" "$@"

%.mo: %.po
	@$(MSGFMT_BIN) --no-hash -o $@ $<
	@if [ "$(@F)" = "$(DOMAIN).mo" ] && [ -f "$(@D)/.fork-overlay.mo" ]; then rm -f "$(@D)/.fork-overlay.mo"; fi

mo:
ifneq (,$(MO_FILES))
	$(MAKE) $(if $(PARALLEL_JOBS),--jobs=$(PARALLEL_JOBS)) $(if $(PARALLEL_LOAD),--load-average=$(PARALLEL_LOAD)) --silent --file=$(SELF) $(MO_FILES)
endif

ifneq (,$(strip $(CHANGED_FORK_MO_FILES)))
$(CHANGED_FORK_MO_FILES): force-fork-mo
.PHONY: force-fork-mo
force-fork-mo:
endif

mo-clean:
ifneq (,$(strip $(MO_FILES) $(FORK_MO_MARKERS)))
	rm -f $(MO_FILES) $(FORK_MO_MARKERS)
endif

pot: po
	mkdir -p $(TEMPLATE_DIR)
	$(XGETTEXT_BIN) --from-code=utf-8 \
		--keyword=C_:1c,2 --keyword=N_:1,2 --keyword=NC_:1c,2,3 \
		--add-comments=@translators \
		reader.lua `find frontend -iname "*.lua" | sort` \
		`find plugins -iname "*.lua" | sort` \
		`find tools -iname "*.lua" | sort` \
		-o $(TEMPLATE_DIR)/$(DOMAIN).pot

po:
	git submodule update --remote l10n
