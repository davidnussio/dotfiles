function mov2wa --description 'Converte video (.mov) in .mp4 H.264/AAC da inviare via WhatsApp'
    argparse h/help -- $argv
    or return

    if set -q _flag_help; or test (count $argv) -eq 0
        echo "Uso: mov2wa VIDEO..."
        echo
        echo "  Crea accanto a ogni video un .mp4 (H.264, AAC, faststart) che WhatsApp accetta."
        echo "  Esempio: mov2wa 'Screen Recording 2026-12-06 at 18.03.40.mov'"
        set -q _flag_help
        return
    end

    if not command -q ffmpeg
        echo "mov2wa: ffmpeg non trovato" >&2
        return 1
    end

    set -l failed 0
    for in in $argv
        if not test -f "$in"
            echo "mov2wa: file non trovato: $in" >&2
            set failed 1
            continue
        end
        set -l out (string replace -r '\.[^./]+$' '' -- "$in")-whatsapp.mp4
        # scale: H.264 con yuv420p vuole larghezza e altezza pari
        ffmpeg -hide_banner -loglevel warning -stats -i "$in" \
            -c:v libx264 -crf 23 -preset medium -pix_fmt yuv420p \
            -vf 'scale=trunc(iw/2)*2:trunc(ih/2)*2' \
            -c:a aac -b:a 128k \
            -movflags +faststart \
            "$out"
        and echo "→ $out"
        or set failed 1
    end
    return $failed
end
