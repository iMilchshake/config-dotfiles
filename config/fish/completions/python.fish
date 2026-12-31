complete -c python -n "__fish_seen_subcommand_from -m" -a "(python -c 'import pkgutil; print(\"\\n\".join(m.name for m in pkgutil.iter_modules()))')"

complete -c python -f -n "not __fish_seen_subcommand_from -m" -a "-m" -d "Run library module as a script"
