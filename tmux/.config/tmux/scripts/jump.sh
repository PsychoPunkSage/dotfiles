#!/usr/bin/env bash
# Two-level jump popup: pick a session, then a window inside it.
#   j/k = move, l/enter = open or jump, h/esc = back
#   / = search; on the session list it also matches window names, best match first
#   typing a name that matches nothing and pressing enter creates that session
#   ctrl-r = rename, ctrl-d = kill, ctrl-x = edit tmux.conf
# Every line starts with a hidden target: "session" or "session:index".

self=$(realpath "$0")
conf="$HOME/.config/tmux/tmux.conf"
here() { tmux display-message -p '#{session_name}'; }
kind() { [[ $1 == *:* ]] && echo window || echo session; }
exact() { [[ $1 == *:* ]] && echo "$1" || echo "=$1"; }

sessions() {
	local cur; cur=$(here)
	tmux list-sessions -F '#{session_last_attached}	#{session_name}	#{session_windows}' |
		sort -rn | cut -f2- |
		awk -F'\t' -v cur="$cur" '
			{ name[NR] = $1; count[NR] = $2; if (length($1) > w) w = length($1) }
			END { for (i = 1; i <= NR; i++)
				printf "%s\t%s %-*s  %d window%s\n", name[i], (name[i] == cur ? "●" : " "),
					w, name[i], count[i], (count[i] == 1 ? "" : "s") }'
}

case "$1" in
list) # $2 = session to show windows of; empty = session list (plus every window matching the query once one is typed)
	if [ -n "$2" ]; then
		tmux list-windows -t "=$2" -F '#{session_name}:#{window_index}	#{?window_active,●, } #{p2:window_index}  #{window_name}'
	else
		sessions
		[ -n "$FZF_QUERY" ] &&
			tmux list-windows -a -F '#{session_name}:#{window_index}	    #{session_name} › #{window_name}'
	fi
	exit ;;
rename)
	k=$(kind "$2")
	[ "$k" = session ] && old=$2 || old=$(tmux display-message -p -t "$2" '#{window_name}')
	read -r -e -i "$old" -p "rename $k > " new
	[ -n "$new" ] && tmux "rename-$k" -t "$(exact "$2")" "$new"
	exit ;;
kill)
	k=$(kind "$2")
	if [ "$k" = session ] && [ "$2" = "$(here)" ]; then
		echo "you're in '$2': switch away before killing it"; sleep 1.5; exit
	fi
	read -r -n1 -p "kill $k '$2'? [y/N] " ok
	[ "$ok" = y ] && tmux "kill-$k" -t "$(exact "$2")"
	exit ;;
config)
	tmux new-window -n tmux.conf "${EDITOR:-nvim} $conf"
	tmux display-popup -C
	exit ;;
esac

pick() { # $1 = session whose windows to list (empty = sessions), $2 = prompt, rest = extra fzf args
	local s=$1 p=$2 vim='j,k,l,h,/' list; shift 2
	list="$self list $(printf %q "$s")"
	# Vim-style normal mode: hjkl move/open/back; "/" switches to ranked search, esc returns
	eval "$list" | fzf --no-sort --delimiter='\t' --with-nth=2 --cycle --prompt="$p" \
		--bind 'j:down,k:up,l:accept,h:abort' \
		--bind "/:unbind($vim)+toggle-sort+change-prompt(${p% > } / )" \
		--bind "esc:transform:[[ \$FZF_PROMPT == *' / ' ]] && echo 'rebind($vim)+toggle-sort+clear-query+change-prompt($p)' || echo abort" \
		--preview='t={1}; [[ $t == *:* ]] || t=$t:; tmux capture-pane -ep -t "=$t"' --preview-window=right,60%,follow \
		--bind "ctrl-r:execute($self rename {1})+reload($list)" \
		--bind "ctrl-d:execute($self kill {1})+reload($list)" \
		--bind "ctrl-x:execute-silent($self config)" \
		"$@" | cut -f1
}

while :; do
	choice=$(pick '' 'session > ' --bind 'enter:accept-or-print-query' --bind "change:reload($self list '')" \
		--header=$'j/k move · l open · h quit · / search all (new name = create)\n^r rename · ^d kill · ^x config')
	[ -n "$choice" ] || exit 0

	# A window picked straight from search: go there
	[[ $choice == *:* ]] && { tmux switch-client -t "$choice"; exit 0; }

	# No match: the typed query comes back instead, so create it and go there
	if ! tmux has-session -t "=$choice" 2>/dev/null; then
		tmux new-session -d -s "$choice" -c "$HOME" && tmux switch-client -t "=$choice"
		exit 0
	fi

	target=$(pick "$choice" "$choice > " \
		--header=$'j/k move · l jump · h back · / search\n^r rename · ^d kill · ^x config')
	[ -n "$target" ] && tmux switch-client -t "$target" && exit 0
done
