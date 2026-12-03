# AnarelMusic Flutter (Liquid Glass Edition)

Aplikasi pemutar musik Android berbasis **Flutter** dengan tema **Liquid Glass** yang diadaptasi langsung dari navbar `KernelSU-main` (SDF Refraction, Chromatic Aberration, Vibrancy, Gravity-Tilt Specular Rim, Damped Spring Physics) dan diterapkan ke seluruh antarmuka.

## Fitur Utama
- **KernelSU Liquid Glass UI Everywhere**: Floating Capsule Navbar dengan drag-to-switch, MiniPlayer kaca, Full Player, Cards, Sheets, dan *Liquid Glass Customization Studio* (termasuk mode *Battery Saver*).
- **YouTube Music InnerTube Engine**: Home Feed, Top Charts per negara, Moods & Genres, Live Search Suggestions, dan halaman detail Album/Artist/Playlist tanpa server backend terpisah.
- **Download Music & Play Offline**: Unduh lagu individual atau seluruh album/playlist, pilih kualitas audio (`High`/`Medium`/`Low`), *Wi-Fi Only*, *Offline Mode*, dan auto-fallback ke file lokal.
- **Local Device Music Scanner**: Scan & putar file MP3/FLAC/M4A/WAV lokal dari penyimpanan HP via Android `MediaStore`.
- **Spotify Public Playlist/Album Importer**: Paste link `open.spotify.com/...` tanpa login atau Spotify Premium — otomatis mencocokkan lagu ke YTMusic untuk streaming penuh & download offline.
- **Depth Music Poster Studio & iPhone-Style Player Cards**: Input foto + pilih 1–2 lagu → auto remove background/subject cutout on-device (`Google ML Kit`) sehingga kartu player ala iPhone berada di belakang karakter sementara background asli tetap utuh, bisa diekspor ke PNG HD atau dijadikan **Live Depth Now Playing**.
- **Fitur Audio Modern**: Synced Karaoke Lyrics (LRCLIB + Share Lyric Card), Liquid Audio Visualizer, 5-Band Android Equalizer & Bass Boost, Speed/Pitch (*Slowed + Nightcore*), A-B Loop, Sleep Timer Fade-Out, Driving Mode, Queue Drag-to-Reorder, Smart Stats, dan JSON Backup.

## Build Android APK
APK otomatis di-build melalui **GitHub Actions** (`.github/workflows/build-android.yml`) setiap push ke branch `main`. Unduh APK dari tab **Actions → Build Android APK → Artifacts**.
