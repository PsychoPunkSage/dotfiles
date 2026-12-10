#!/usr/bin/env bash

languages=$(echo "rust c cpp go lua bash" | tr ' ' '\n')
core_utils=$(echo "find awk sed mv tr" | tr ' ' '\n')

selector=$(printf "$languages\n$core_utils" | fzf) || exit
read -p "query: " query

if printf "$languages" | rg -q $selector; then
    url="cht.sh/$selector/"
else
    url="cht.sh/$selector~"
fi

curl $url${query// /+} | bat --paging=always
