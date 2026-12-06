# Spotlight: open, type, walk the categories (→ at the end of the text, then Tab), move, close.
ipc shell open spotlight
wait_s 0.8
shot sp-empty
text niri
wait_s 1
shot sp-all
key Right
wait_s 0.5
shot sp-apps
key Tab
wait_s 0.6
shot sp-files
key Down Down
wait_s 0.4
shot sp-files-down
key Tab
wait_s 1
shot sp-content
key shift+Tab shift+Tab shift+Tab
wait_s 0.4
key BackSpace BackSpace BackSpace BackSpace
text hel
wait_s 0.6
shot sp-apps-hel
key Escape
wait_s 0.6
shot sp-closed
