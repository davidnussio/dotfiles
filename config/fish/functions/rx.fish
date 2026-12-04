function rx --description 'Rex: una sessione per cartella, con layout opzionale'
    argparse h/help r/random 'n/name=' l/list a/add -- $argv
    or return

    if set -q _flag_help
        echo "Uso: rx [layout] [opzioni]"
        echo
        echo "  Apre (o riprende) nell'app Rex la sessione della cartella corrente."
        echo "  Nome sessione: la cartella. Il layout vale solo quando la sessione nasce."
        echo
        echo "  layout             un layout di ~/.config/rex/init.lua (rx -l per l'elenco)"
        echo "  -a, --add          aggiunge i tab del layout alla sessione corrente"
        echo "  -n, --name NOME    usa NOME come nome della sessione"
        echo "  -r, --random       nome casuale scelto da Rex (nuova sessione ogni volta)"
        echo "  -l, --list         elenca layout e sessioni"
        echo
        echo "Esempi:"
        echo "  rx                 # sessione 'dotfiles' in ~/dotfiles"
        echo "  rx dev             # sessione 'dotfiles', creata con il layout dev"
        echo "  rx dev -r          # layout dev, sessione con nome casuale"
        echo "  rx term -a         # tab del layout term nella sessione corrente"
        return 0
    end

    if not command -q rex
        echo "rx: comando rex non trovato" >&2
        return 1
    end

    set -l layouts (rex do layouts --json 2>/dev/null | jq -r '.[]')

    if set -q _flag_list
        echo "Layout:"
        printf '  %s\n' $layouts
        echo "Sessioni:"
        rex ls --json 2>/dev/null | jq -r '.sessions[].label' | string replace -r '^' '  '
        return 0
    end

    if test (count $argv) -gt 1
        echo "rx: un solo layout alla volta (rx -h per l'aiuto)" >&2
        return 1
    end

    set -l layout $argv[1]
    if test -n "$layout"; and not contains -- $layout $layouts
        echo "rx: layout non trovato: $layout" >&2
        echo "    disponibili: "(string join ', ' $layouts) >&2
        return 1
    end

    # Nella sessione corrente: aggiunge i tab del layout
    if set -q _flag_add
        if not set -q REX_BLOCK
            echo "rx: --add funziona solo dentro Rex" >&2
            return 1
        end
        if test -z "$layout"
            echo "rx: --add vuole un layout" >&2
            return 1
        end
        rex do layout name=$layout cwd=$PWD >/dev/null
        return
    end

    set -l session
    if not set -q _flag_random
        set session $_flag_name
        if test -z "$session"
            set session (path basename $PWD)
            test "$PWD" = "$HOME"; and set session home
        end
        # Solo caratteri sicuri per i nomi di sessione
        set session (string replace -ra '[^A-Za-z0-9._-]+' '-' -- $session | string trim -c '-')
    end

    # Sessione esistente: riprendila nell'app
    if test -n "$session"
        set -l id (rex ls --json 2>/dev/null | jq -r --arg l $session '.sessions[] | select(.label == $l) | .session_id' | head -1)
        if test -n "$id"
            test -n "$layout"; and echo "rx: la sessione $session esiste già, il layout $layout non viene applicato" >&2
            _rx_show $id $session
            return
        end
    end

    # Nuova sessione qui; col layout, il tab iniziale vuoto lascia il posto ai suoi
    set -l new (rex new $session --cwd $PWD --json)
    or return
    set -l id (echo $new | jq -r '.session_id')
    if test -n "$layout"
        set -l first (echo $new | jq -r '.initial_windows[0].window_id')
        if rex do layout name=$layout cwd=$PWD show=false -s $id >/dev/null
            rex window close -s $id $first >/dev/null
        end
    end
    _rx_show $id $session
end

# Porta l'app Rex sulla sessione; serve Remote Control (Settings > General)
function _rx_show --argument-names id label
    if not rex do session.select session_id=$id >/dev/null 2>&1
        echo "rx: sessione $label pronta, ma l'app non ci passa da sola." >&2
        echo "    Attiva Remote Control in Rex > Settings > General, o aprila con ⇧⌘K." >&2
    end
end
