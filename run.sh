#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

INPUT_DIR="./input"
PROCESSING_DIR="./processing"
DONE_DIR="./processing/done"
OUTPUT_DIR="./output"

# Přepsatelné z prostředí, např.: WHISPER_MODEL=medium ./process.sh
WHISPER_MODEL="${WHISPER_MODEL:-large-v3}"
WHISPER_LANG="${WHISPER_LANG:-cs}"

mkdir -p "$INPUT_DIR" "$PROCESSING_DIR" "$DONE_DIR" "$OUTPUT_DIR"

shopt -s nullglob nocaseglob
files=("$INPUT_DIR"/*.mkv "$INPUT_DIR"/*.mka)
shopt -u nocaseglob

if [ ${#files[@]} -eq 0 ]; then
	echo "Ve složce $INPUT_DIR nejsou žádné .mkv/.mka soubory."
	exit 0
fi

transcribe() { # $1 = cesta k souboru, $2 = index audio stopy, $3 = název výstupního SRT
	local src="$1" idx="$2" label="$3" out_dir="$4"
	local wav
	wav="$(mktemp --suffix=.wav)"
	# Whisper stejně převzorkovává na 16 kHz mono — připravíme mu to rovnou.
	ffmpeg -hide_banner -loglevel error -y -i "$src" -map "0:a:$idx" -ac 1 -ar 16000 "$wav"
	# condition_on_previous_text False omezuje halucinace v dlouhých tichých úsecích
	whisper "$wav" --model "$WHISPER_MODEL" --language "$WHISPER_LANG" \
		--output_format srt --output_dir "$out_dir" \
		--condition_on_previous_text False --verbose False
	mv "$out_dir/$(basename "${wav%.wav}").srt" "$out_dir/$label.srt"
	rm -f "$wav"
	echo "   -> $out_dir/$label.srt"
}

for src in "${files[@]}"; do
	name="$(basename "$src")"
	work="$PROCESSING_DIR/$name"
	mv "$src" "$work"
	echo "== Zpracovávám: $name"

	# Datum a čas z názvu souboru (OBS: "2026-07-22 14-30-05.mkv"), jinak z mtime
	if [[ "$name" =~ ([0-9]{4}-[0-9]{2}-[0-9]{2})[\ _-]([0-9]{2}-[0-9]{2}-[0-9]{2}) ]]; then
		stamp="${BASH_REMATCH[1]}_${BASH_REMATCH[2]}"
	else
		stamp="$(date -r "$work" +%Y-%m-%d_%H-%M-%S)"
	fi

	out="$OUTPUT_DIR/$stamp"
	mkdir -p "$out"

	streams="$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$work" | wc -l)"
	echo "   Nalezeno audio stop: $streams"

	# Stopa 1 (kombinované audio) -> mp3
	ffmpeg -hide_banner -loglevel error -y -i "$work" -map 0:a:0 -c:a libmp3lame -q:a 2 "$out/audio.mp3"
	echo "   -> $out/audio.mp3"

	if [ "$streams" -ge 3 ]; then
		transcribe "$work" 1 "druha-strana" "$out"
		transcribe "$work" 2 "ja" "$out"
	else
		echo "   ! Soubor nemá 3 audio stopy (stopa 2 = druhá strana, stopa 3 = já), SRT přeskakuji."
	fi

	mv "$work" "$DONE_DIR/$name"
	echo "== Hotovo: $out"
done
