/// Where the recorded root audio is hosted (made by tool/generate_audio.py
/// and uploaded to Cloudflare Pages): one flat folder of MP3s named by
/// [rootAudioSlug], so ك ت ب is `<this>k-t-b.mp3`.
///
/// The files are streamed from here, never bundled with the app. Empty
/// would mean no audio: roots get no speaker and nothing plays.
const rootAudioBaseUrl = 'https://arabic-decoded.pages.dev/audio/';
