function vcompress --description 'Compress video to a target size (e.g., 25MB for Discord/WhatsApp) or constant quality (CRF)'
    if not type -q ffmpeg
        echo "vcompress: ffmpeg is not installed"
        return 1
    end

    argparse 'h/help' 'f/force' 'overwrite' 'c/crf=' 'r/max-height=' 'fps=' '1/fast' -- $argv
    or return 1

    if set -q _flag_help; or test (count $argv) -lt 1
        echo "Usage: vcompress [options] <video-file> [target-mb] [output-file]"
        echo ""
        echo "Options:"
        echo "  -c, --crf <0-51>           Compress using Constant Rate Factor instead of target MB"
        echo "  -r, --max-height <px>      Cap maximum video height (e.g. 720 or 1080)"
        echo "  --fps <rate>               Set target frame rate (e.g. 24, 30, 60)"
        echo "  -1, --fast                 Use single-pass ABR instead of 2-pass in target-size mode"
        echo "  -f, --force, --overwrite   Overwrite existing output and bypass already-compressed checks"
        echo "  -h, --help                 Show this help message"
        echo ""
        echo "Examples:"
        echo "  vcompress recording.mp4              -> targets ~25MB (Discord/WhatsApp limit)"
        echo "  vcompress recording.webm 10          -> targets ~10MB (recording_compressed.mp4)"
        echo "  vcompress recording.mp4 --crf 28     -> compresses using CRF 28"
        echo "  vcompress video.mkv 15 out.mp4       -> targets ~15MB into out.mp4"
        echo "  vcompress -r 720 --fps 30 video.mp4 10 -> caps 720p, 30 fps, and targets ~10MB"
        return 0
    end

    set -l force 0
    if set -q _flag_force; or set -q _flag_overwrite
        set force 1
    end

    set -l fast_mode 0
    if set -q _flag_fast
        set fast_mode 1
    end

    set -l fps_val ""
    if set -q _flag_fps
        set fps_val (string replace ',' '.' "$_flag_fps")
        if not string match -qr '^[0-9]+(\.[0-9]+)?$' "$fps_val"; or not LC_NUMERIC=C awk -v f="$fps_val" 'BEGIN { exit !(f > 0 && f <= 240) }'
            echo "vcompress: Invalid --fps '$_flag_fps' (must be a number between 0 and 240)."
            return 1
        end
    end

    set -l input $argv[1]
    if not test -f "$input"
        echo "vcompress: File '$input' not found."
        return 1
    end

    set -l mode "size"
    set -l target_mb "25"
    set -l crf_val ""
    set -l output ""

    if set -q _flag_crf
        set mode "crf"
        set crf_val "$_flag_crf"
        if not string match -qr '^[0-9]+$' "$crf_val"; or test "$crf_val" -lt 0; or test "$crf_val" -gt 51
            echo "vcompress: Invalid CRF '$crf_val' (must be an integer between 0 and 51)."
            return 1
        end
        if test (count $argv) -ge 2; and test -n "$argv[2]"
            set output "$argv[2]"
        end
    else if test (count $argv) -ge 2; and test -n "$argv[2]"
        set -l arg2 "$argv[2]"
        if string match -qri '^crf[=:]?([0-9]+)$' "$arg2"
            set mode "crf"
            set crf_val (string replace -ri '^crf[=:]?' '' "$arg2")
            if test "$crf_val" -lt 0; or test "$crf_val" -gt 51
                echo "vcompress: Invalid CRF '$crf_val' (must be an integer between 0 and 51)."
                return 1
            end
            if test (count $argv) -ge 3; and test -n "$argv[3]"
                set output "$argv[3]"
            end
        else if string match -qri '\.(mp4|mkv|webm|mov|avi|m4v)$' "$arg2"; and test (count $argv) -lt 3
            set output "$arg2"
        else
            set -l parsed (string replace -ri 'mb?$' '' "$arg2" | string replace ',' '.')
            if not string match -qr '^[0-9]+(\.[0-9]+)?$' "$parsed"
                echo "vcompress: Invalid target size '$arg2'. Pass size in MB (e.g. 10 or 10MB) or use --crf <0-51>."
                return 1
            end
            if not LC_NUMERIC=C awk -v t="$parsed" 'BEGIN { exit !(t > 0) }'
                echo "vcompress: Target size must be greater than 0 MB."
                return 1
            end
            set target_mb "$parsed"
            if test (count $argv) -ge 3; and test -n "$argv[3]"
                set output "$argv[3]"
            end
        end
    end

    set -l max_h ""
    if set -q _flag_max_height
        set max_h "$_flag_max_height"
        if not string match -qr '^[0-9]+$' "$max_h"; or test "$max_h" -le 0
            echo "vcompress: Invalid --max-height '$max_h' (must be a positive integer)."
            return 1
        end
    end

    set -l base (string replace -r '\.[^.]+$' '' "$input")
    if test -z "$output"
        set output "$base"_compressed.mp4
    end

    set -l in_real (realpath -m -- "$input" 2>/dev/null; or echo "$input")
    set -l out_real (realpath -m -- "$output" 2>/dev/null; or echo "$output")
    if test "$in_real" = "$out_real"
        echo "vcompress: Input and output files are identical ('$input')."
        return 1
    end

    # Overwrite guard (auto-clean 0-byte leftovers from failed runs)
    if test -e "$output"
        set -l existing_bytes (stat -c%s -- "$output" 2>/dev/null; or echo 0)
        if test "$existing_bytes" -eq 0
            echo "⚠ Removing empty leftover file: $output (0 bytes)"
            rm -f -- "$output"
        else if test "$force" -eq 0
            set -l existing_size (command du -h "$output" | cut -f1 | string trim)
            echo "⚠ Already compressed: '$output' already exists ($existing_size)."
            echo "  Use -f / --force / --overwrite to overwrite it."
            return 1
        end
    end

    set -l orig_size (command du -h "$input" | cut -f1 | string trim)
    set -l orig_bytes (stat -c%s -- "$input" 2>/dev/null; or echo 0)

    # Smart alerts for already-compressed inputs or files already within target MB
    if test "$force" -eq 0
        if string match -qri '_compressed\.[^.]+$' "$input"
            echo "⚠ Input '$input' appears to be already compressed (*_compressed.*)."
            echo "  Use -f / --force / --overwrite to compress it again."
            return 1
        end

        if test "$mode" = "size"; and test "$orig_bytes" -gt 0
            set -l target_bytes (math -s0 "$target_mb * 1000000")
            if test "$orig_bytes" -le "$target_bytes"
                set -l orig_mb (LC_NUMERIC=C awk -v b="$orig_bytes" 'BEGIN { printf "%.2f", b / 1000000 }')
                echo "⚠ '$input' is already $orig_size (~$orig_mb MB), already within the "$target_mb"MB target."
                echo "  Skipping to avoid bloating the file. Use a smaller target (e.g. vcompress \"$input\" <mb>), CRF mode (--crf 28), or -f / --force."
                return 1
            end
        end
    end

    # Probe dimensions, duration, and audio presence
    set -l v_width ""
    set -l v_height ""
    set -l duration ""
    set -l has_audio 0

    if type -q ffprobe
        ffprobe -v error -select_streams v:0 \
            -show_entries stream=width,height \
            -of default=noprint_wrappers=1 "$input" | while read -l line
            switch "$line"
                case 'width=*'
                    set v_width (string replace 'width=' '' "$line")
                case 'height=*'
                    set v_height (string replace 'height=' '' "$line")
            end
        end

        set duration (ffprobe -v error -show_entries format=duration \
            -of default=noprint_wrappers=1:nokey=1 "$input" | head -n 1 | string trim)

        set -l a_stream (ffprobe -v error -select_streams a:0 \
            -show_entries stream=codec_type \
            -of default=noprint_wrappers=1:nokey=1 "$input" | head -n 1 | string trim)
        if test -n "$a_stream"
            set has_audio 1
        end
    end

    set -l dims_even 1
    if string match -qr '^[0-9]+$' "$v_width"; and string match -qr '^[0-9]+$' "$v_height"
        if test (math "$v_width % 2") -ne 0; or test (math "$v_height % 2") -ne 0
            set dims_even 0
        end
    end

    set -l vf_chain "pad=ceil(iw/2)*2:ceil(ih/2)*2"
    if test -n "$max_h"
        set vf_chain "scale=-2:'min($max_h,ih)',pad=ceil(iw/2)*2:ceil(ih/2)*2"
    end
    if test -n "$fps_val"
        set vf_chain "fps=$fps_val,$vf_chain"
    end

    echo "==> Compressing video: $input ($orig_size) -> $output"
    if test -n "$fps_val"
        echo "ℹ Target FPS: $fps_val"
    end
    if test "$dims_even" -eq 0; and test -z "$max_h"
        set -l even_w (math -s0 "ceil($v_width / 2) * 2")
        set -l even_h (math -s0 "ceil($v_height / 2) * 2")
        echo "ℹ Adjusting odd dimensions ("$v_width"x"$v_height" -> "$even_w"x"$even_h") for H.264/yuv420p compatibility."
    end

    set -l out_dir (dirname -- "$output")
    set -l out_name (basename -- "$output")
    mkdir -p -- "$out_dir"
    set -l tmp_output "$out_dir/.vcompress_tmp_$fish_pid""_$out_name"

    set -l rc 1
    if test "$mode" = "crf"
        echo "  CRF mode: $crf_val (constant quality)"
        set -l audio_args -an
        if test "$has_audio" -eq 1; or not type -q ffprobe
            set audio_args -c:a aac -b:a 128k
        end
        ffmpeg -hide_banner -loglevel warning -stats -i "$input" \
            -vf "$vf_chain" \
            -c:v libx264 -pix_fmt yuv420p -preset fast -crf "$crf_val" \
            $audio_args -movflags +faststart \
            -y "$tmp_output"
        set rc $status
    else if test -n "$duration"; and LC_NUMERIC=C awk -v d="$duration" 'BEGIN { exit !(d > 0) }'
        # Target size in decimal MB (1 MB = 1,000,000 bytes) with 6% container overhead safety margin
        set -l total_bitrate (math -s0 "($target_mb * 8000 * 0.94) / $duration")
        set -l audio_bitrate 0
        set -l audio_args -an

        if test "$has_audio" -eq 1
            if test "$total_bitrate" -lt 250
                set audio_bitrate 64
            else if test "$total_bitrate" -lt 500
                set audio_bitrate 96
            else
                set audio_bitrate 128
            end
            set audio_args -c:a aac -b:a "$audio_bitrate"k
        end

        set -l video_bitrate (math -s0 "$total_bitrate - $audio_bitrate")
        set -l dur_int (math -s0 "round($duration)")
        if test "$video_bitrate" -lt 100
            set video_bitrate 100
            echo "⚠ Target size is very tight for duration ("$dur_int"s); consider --max-height 720 or --fps 30."
        end

        if test "$fast_mode" -eq 1
            echo "  Duration: "$dur_int"s | Target: ~"$target_mb"MB | 1-pass Video: "$video_bitrate"k | Audio: "$audio_bitrate"k"
            set -l maxrate (math -s0 "$video_bitrate * 1.5")
            set -l bufsize (math -s0 "$video_bitrate * 2")
            ffmpeg -hide_banner -loglevel warning -stats -i "$input" \
                -vf "$vf_chain" \
                -c:v libx264 -pix_fmt yuv420p -b:v "$video_bitrate"k -maxrate "$maxrate"k -bufsize "$bufsize"k \
                -preset fast $audio_args -movflags +faststart \
                -y "$tmp_output"
            set rc $status
        else
            echo "  Duration: "$dur_int"s | Target: ~"$target_mb"MB | 2-pass Video: "$video_bitrate"k | Audio: "$audio_bitrate"k"
            set -l passdir "/tmp/vcompress_pass_$fish_pid"
            mkdir -p -- "$passdir"
            set -l passlog "$passdir/ffmpeg2pass"

            ffmpeg -hide_banner -loglevel warning -stats -i "$input" \
                -vf "$vf_chain" \
                -c:v libx264 -pix_fmt yuv420p -b:v "$video_bitrate"k \
                -preset fast -pass 1 -passlogfile "$passlog" -an -f null /dev/null
            set rc $status

            if test $rc -eq 0
                ffmpeg -hide_banner -loglevel warning -stats -i "$input" \
                    -vf "$vf_chain" \
                    -c:v libx264 -pix_fmt yuv420p -b:v "$video_bitrate"k \
                    -preset fast -pass 2 -passlogfile "$passlog" $audio_args -movflags +faststart \
                    -y "$tmp_output"
                set rc $status
            end

            rm -rf -- "$passdir"
        end
    else
        echo "  Duration unavailable; using fallback CRF 28"
        set -l audio_args -an
        if test "$has_audio" -eq 1; or not type -q ffprobe
            set audio_args -c:a aac -b:a 128k
        end
        ffmpeg -hide_banner -loglevel warning -stats -i "$input" \
            -vf "$vf_chain" \
            -c:v libx264 -pix_fmt yuv420p -preset fast -crf 28 \
            $audio_args -movflags +faststart \
            -y "$tmp_output"
        set rc $status
    end

    if test $rc -eq 0; and test -s "$tmp_output"
        mv -f -- "$tmp_output" "$output"
        set -l new_size (command du -h "$output" | cut -f1 | string trim)
        set -l new_bytes (stat -c%s -- "$output" 2>/dev/null; or echo 0)
        set -l delta_str ""
        if test "$orig_bytes" -gt 0; and test "$new_bytes" -gt 0
            set delta_str (LC_NUMERIC=C awk -v o="$orig_bytes" -v n="$new_bytes" 'BEGIN { printf " (%+.1f%%)", ((n - o) / o) * 100 }')
        end
        echo ""
        echo "✔ Video successfully compressed!"
        echo "  Source : $input ($orig_size)"
        echo "  Output : $output ($new_size$delta_str)"
        if test "$orig_bytes" -gt 0; and test "$new_bytes" -gt "$orig_bytes"
            echo "⚠ Output ended up larger than source; consider a higher --crf value or smaller target."
        end
    else
        rm -f -- "$tmp_output"
        echo "❌ Error compressing video."
        return 1
    end
end
