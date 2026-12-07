# Dotfiles Makefile: thin wrapper around GNU stow.
#
# Each top-level package directory mirrors $HOME, so `stow <pkg>` symlinks
# e.g. tmux/.config/tmux -> ~/.config/tmux and zsh/.zshrc -> ~/.zshrc.
# firefox/ and scripts/ are not stow packages (see the firefox target).

TARGET   := $(HOME)
PACKAGES := bash zsh ghostty hypr kitty nvim starship tmux waybar
STOW     := stow --dir=$(CURDIR) --target=$(TARGET)

# Firefox's profile lives outside ~/.config and the snap sandbox won't follow
# a symlink into hidden dirs, so userChrome.css is copied, not stowed.
FIREFOX_PROFILE := $(firstword $(wildcard $(HOME)/snap/firefox/common/.mozilla/firefox/*.default) $(wildcard $(HOME)/.mozilla/firefox/*.default*))

.PHONY: all $(PACKAGES) unstow restow status firefox help

all: $(PACKAGES) firefox

$(PACKAGES):
	$(STOW) --restow $@

unstow:
	$(STOW) --delete $(PACKAGES)

restow:
	$(STOW) --restow $(PACKAGES)

# A package is linked when every entry it places in $HOME (or ~/.config)
# resolves back into this repo.
status:
	@for p in $(PACKAGES); do \
		for src in $(CURDIR)/$$p/.config/* $(CURDIR)/$$p/.[!.]*; do \
			[ -e "$$src" ] && [ "$$(basename "$$src")" != .config ] || continue; \
			dst="$(TARGET)/$${src#$(CURDIR)/$$p/}"; \
			if [ "$$(readlink -f "$$dst")" = "$$src" ]; then \
				echo "[$$p] OK       $$dst"; \
			else \
				echo "[$$p] MISSING  $$dst"; \
			fi; \
		done; \
	done

firefox:
	@if [ -z "$(FIREFOX_PROFILE)" ]; then \
		echo "[firefox] no profile found under ~/snap/firefox or ~/.mozilla, skipping"; \
	else \
		mkdir -p "$(FIREFOX_PROFILE)/chrome"; \
		cp "$(CURDIR)/firefox/userChrome.css" "$(FIREFOX_PROFILE)/chrome/userChrome.css"; \
		echo "[firefox] copied userChrome.css -> $(FIREFOX_PROFILE)/chrome/"; \
		if ! grep -q 'legacyUserProfileCustomizations' "$(FIREFOX_PROFILE)/user.js" 2>/dev/null; then \
			echo 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);' >> "$(FIREFOX_PROFILE)/user.js"; \
			echo "[firefox] enabled legacyUserProfileCustomizations.stylesheets in user.js"; \
		fi; \
		echo "[firefox] fully restart Firefox to apply"; \
	fi

help:
	@echo "make all        stow every package and copy firefox userChrome.css"
	@echo "make <pkg>      stow one package: $(PACKAGES)"
	@echo "make restow     re-link all packages (after adding/removing files)"
	@echo "make unstow     remove all symlinks this repo created"
	@echo "make status     show which package links are in place"
	@echo "make firefox    copy firefox/userChrome.css into the live profile"
