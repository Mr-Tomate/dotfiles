function vconv --description 'Convert video to MP4 (or other formats) with high compatibility (ideal for KDE/screen recordings)'
    if not type -q ffmpeg
        echo "vconv: ffmpeg is not installed"
        return 1
    end

    argparse 'h/help' 'f/force' 'overwrite' 'fps=' -- $argv
    or return 1

    if set -q _flag_help; or test (count $argv) -lt 1
        echo "Usage: vconv [options] <source-file> [target-format-or-output-file]"
        echo ""
        echo "Options:"
        echo "  --fps <rate>               Set target frame rate (e.g. 24, 30, 60)"
        echo "  -f, --force, --overwrite   Overwrite existing output and force re-encoding"
        echo "  -h, --help                 Show this help message"
        echo ""
        echo "Examples:"
        echo "  vconv recording.webm             -> converts to recording.mp4 (universal H.264/AAC)"
        echo "  vconv recording.webm mp4         -> converts to recording.mp4"
        echo "  vconv --fps 30 recording.webm    -> converts to 30 fps recording.mp4"
        echo "  vconv video.mkv output.mp4       -> converts to output.mp4"
        echo "  vconv video.mp4 webm             -> converts to video.webm"
        echo "  vconv -f recording.webm          -> forces overwrite if recording.mp4 exists"
        return 0
    end

    set -l force 0
    if set -q _flag_force; or set -q _flag_overwrite
        set force 1
    end

    set -l fps_val ""
    if set -q _flag_fps
        set fps_val (string replace ',' '.' "$_flag_fps")
        if not string match -qr '^[0-9]+(\.[0-9]+)?$' "$fps_val"; or not LC_NUMERIC=C awk -v f="$fps_val" 'BEGIN { exit !(f > 0 && f <= 240) }'
            echo "vconv: Invalid --fps '$_flag_fps' (must be a number between 0 and 240)."
            return 1
        end
    end

    set -l input $argv[1]
    if not test -f "$input"
        echo "vconv: File '$input' not found."
        return 1
    end

    set -l base (string replace -r '\.[^.]+$' '' "$input")
    set -l output ""

    if test (count $argv) -ge 2; and test -n "$argv[2]"
        set -l target $argv[2]
        if string match -qr '^\.?[A-Za-z0-9]+$' "$target"
            set -l ext (string lower (string replace -r '^\.' '' "$target"))
            set output "$base.$ext"
        else
            set output "$target"
        end
    else
        set output "$base.mp4"
    end

    set -l in_real (realpath -m -- "$input" 2>/dev/null; or echo "$input")
    set -l out_real (realpath -m -- "$output" 2>/dev/null; or echo "$output")
    if test "$in_real" = "$out_real"
        echo "vconv: Input and output files are identical ('$input')."
        return 1
    end

    set -l out_ext (string lower (string match -r '\.[^.]+$' "$output"))
    set -l in_ext (string lower (string match -r '\.[^.]+$' "$input"))

    # Overwrite guard (auto-clean 0-byte leftovers from failed runs)
    if test -e "$output"
        set -l existing_bytes (stat -c%s -- "$output" 2>/dev/null; or echo 0)
        if test "$existing_bytes" -eq 0
            echo "⚠ Removing empty leftover file: $output (0 bytes)"
            rm -f -- "$output"
        else if test "$force" -eq 0
            set -l existing_size (command du -h "$output" | cut -f1 | string trim)
            echo "⚠ Already converted: '$output' already exists ($existing_size)."
            echo "  Use -f / --force / --overwrite to overwrite it."
            return 1
        end
    end

    # Probe video & audio streams for smart alerts and odd-dimension detection
    set -l v_codec ""
    set -l v_pix_fmt ""
    set -l v_width ""
    set -l v_height ""
    set -l a_codec ""

    if type -q ffprobe
        ffprobe -v error -select_streams v:0 \
            -show_entries stream=codec_name,pix_fmt,width,height \
            -of default=noprint_wrappers=1 "$input" | while read -l line
            switch "$line"
                case 'codec_name=*'
                    set v_codec (string replace 'codec_name=' '' "$line")
                case 'pix_fmt=*'
                    set v_pix_fmt (string replace 'pix_fmt=' '' "$line")
                case 'width=*'
                    set v_width (string replace 'width=' '' "$line")
                case 'height=*'
                    set v_height (string replace 'height=' '' "$line")
            end
        end

        set a_codec (ffprobe -v error -select_streams a:0 \
            -show_entries stream=codec_name \
            -of default=noprint_wrappers=1:nokey=1 "$input" | head -n 1 | string trim)
    end

    set -l dims_even 1
    if string match -qr '^[0-9]+$' "$v_width"; and string match -qr '^[0-9]+$' "$v_height"
        if test (math "$v_width % 2") -ne 0; or test (math "$v_height % 2") -ne 0
            set dims_even 0
        end
    end

    if test "$out_ext" = ".mp4"; and test "$force" -eq 0; and test -z "$fps_val"
        if test "$in_ext" = ".mp4"; and test "$v_codec" = "h264"; and test "$v_pix_fmt" = "yuv420p"; and test "$dims_even" -eq 1
            if test -z "$a_codec"; or test "$a_codec" = "aac"
                echo "⚠ Source '$input' is already a web-compatible MP4 (h264/yuv420p, "$v_width"x"$v_height")."
                echo "  Use -f / --force / --overwrite to force re-encoding."
                return 1
            end
        end
    end

    echo "==> Converting: $input -> $output"
    if test -n "$fps_val"
        echo "ℹ Target FPS: $fps_val"
    end
    if test "$out_ext" = ".mp4"; and test "$dims_even" -eq 0
        set -l even_w (math -s0 "ceil($v_width / 2) * 2")
        set -l even_h (math -s0 "ceil($v_height / 2) * 2")
        echo "ℹ Adjusting odd dimensions ("$v_width"x"$v_height" -> "$even_w"x"$even_h") for H.264/yuv420p compatibility."
    end

    set -l orig_size (command du -h "$input" | cut -f1 | string trim)
    set -l orig_bytes (stat -c%s -- "$input" 2>/dev/null; or echo 0)

    set -l out_dir (dirname -- "$output")
    set -l out_name (basename -- "$output")
    mkdir -p -- "$out_dir"
    set -l tmp_output "$out_dir/.vconv_tmp_$fish_pid""_$out_name"

    set -l audio_args -c:a aac -b:a 192k
    if test -z "$a_codec"; and type -q ffprobe
        set audio_args -an
    end

    set -l vf_chain "pad=ceil(iw/2)*2:ceil(ih/2)*2"
    set -l vf_args
    if test -n "$fps_val"
        set vf_chain "fps=$fps_val,$vf_chain"
        set vf_args -vf "fps=$fps_val"
    end

    if test "$out_ext" = ".mp4"
        # Optimal configuration for maximum compatibility (KDE Spectacle/Discord/WhatsApp/Web)
        # - pad ensures even dimensions required by libx264 + yuv420p
        # - movflags +faststart moves metadata to the beginning of the file for instant streaming
        ffmpeg -hide_banner -loglevel warning -stats -i "$input" \
            -vf "$vf_chain" \
            -c:v libx264 -pix_fmt yuv420p -preset fast -crf 22 \
            $audio_args \
            -movflags +faststart \
            -y "$tmp_output"
    else if test "$out_ext" = ".webm"
        set -l webm_audio -c:a libopus -b:a 128k
        if test -z "$a_codec"; and type -q ffprobe
            set webm_audio -an
        end
        ffmpeg -hide_banner -loglevel warning -stats -i "$input" \
            $vf_args \
            -c:v libvpx-vp9 -crf 30 -b:v 0 \
            $webm_audio \
            -y "$tmp_output"
    else
        # Generic container conversion preserving streams if possible
        ffmpeg -hide_banner -loglevel warning -stats -i "$input" $vf_args -y "$tmp_output"
    end

    set -l rc $status
    if test $rc -eq 0; and test -s "$tmp_output"
        mv -f -- "$tmp_output" "$output"
        set -l new_size (command du -h "$output" | cut -f1 | string trim)
        set -l new_bytes (stat -c%s -- "$output" 2>/dev/null; or echo 0)
        set -l delta_str ""
        if test "$orig_bytes" -gt 0; and test "$new_bytes" -gt 0
            set delta_str (LC_NUMERIC=C awk -v o="$orig_bytes" -v n="$new_bytes" 'BEGIN { printf " (%+.1f%%)", ((n - o) / o) * 100 }')
        end
        echo ""
        echo "✔ Successfully converted!"
        echo "  Source : $input ($orig_size)"
        echo "  Output : $output ($new_size$delta_str)"
    else
        rm -f -- "$tmp_output"
        echo "❌ Error converting video."
        return 1
    end
end
