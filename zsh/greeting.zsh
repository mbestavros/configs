# Startup message. Set GREETING=0 in install.conf to turn it off.

print "$(whoami), welcome to $(uname -n)!"
if (( $+commands[fortune] )); then
  print
  fortune
fi
print -- "--------------------------------\n"
ls
