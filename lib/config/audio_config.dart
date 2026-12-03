/// Where the recorded audio is hosted (made by tool/generate_audio.py and
/// uploaded to the Cloudflare R2 bucket `arabic`): a folder per kind,
/// roots/ named by rootAudioSlug (`<this>roots/k-t-b.mp3`) and the rest by
/// speechFileName.
///
/// The files are streamed from here, never bundled with the app. This is
/// the bucket's r2.dev address, which Cloudflare rate-limits: swap in a
/// custom domain on the bucket if the app gets busy.
const rootAudioBaseUrl = 'https://pub-257adf2e66794358820dc21b1ac51272.r2.dev/';
