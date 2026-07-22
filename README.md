# extract-mp3-and-srt

Zpracování audio nahrávek schůzek z OBS (`.mkv`/`.mka`) — vytáhne mp3 a přepisy do SRT.

## Předpoklady

OBS nahrává audio do tří oddělených stop:

1. kombinované audio (obě strany)
2. jen druhá strana
3. jen já

Dále je potřeba mít nainstalované `ffmpeg` a [openai-whisper](https://github.com/openai/whisper) (`pip install openai-whisper`). Přepis běží na GPU, pokud je k dispozici CUDA.

## Použití

1. Nahrávky hoď do `./input/`.
2. Spusť `./process.sh`.

Skript pro každý soubor:

1. Přesune ho do `./processing/`.
2. Z názvu souboru vezme datum a čas (OBS formát `2026-07-22 09-15-30.mka`); když v názvu nejsou, použije čas změny souboru.
3. Do `./output/{datum}_{čas}/` vytvoří:
   - `audio.mp3` — kombinované audio (stopa 1)
   - `druha-strana.srt` — whisper přepis stopy 2
   - `ja.srt` — whisper přepis stopy 3
4. Originál odloží do `./processing/done/` — nemaže se, kdyby se zpracování pokazilo; složku lze čas od času ručně promazat.

Když soubor nemá tři audio stopy, vytvoří se jen mp3 a přepisy se přeskočí.

## Konfigurace

Model a jazyk whisperu jdou přepsat proměnnými prostředí:

```bash
WHISPER_MODEL=turbo WHISPER_LANG=cs ./process.sh
```

Výchozí je `large-v3` (nejpřesnější, potřebuje ~10 GB VRAM a je pomalý — hodinová schůzka může trvat desítky minut). Když nestačí paměť GPU, použij `turbo` — je skoro stejně přesný a výrazně rychlejší. Při prvním běhu si whisper model stáhne (~3 GB pro large-v3).
