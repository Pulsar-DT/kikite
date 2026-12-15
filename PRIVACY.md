# Kikite Privacy Policy

*Last updated: December 2026*

Kikite is a self-hosted music player client for Onzoku and OpenSubsonic-compatible servers.

## Data Collection & Telemetry

- **No telemetry or analytics:** Kikite does not collect, track, or transmit usage analytics, crash telemetry, advertising identifiers, or personal data to the developers or any third party.
- **No third-party ad or tracking SDKs:** Kikite does not include advertising networks or cross-app tracking SDKs.

## Network Connections

- **Your servers only:** Kikite connects only to the music server URL(s) you explicitly configure, a host server you explicitly join via a Listen-Along invite link (using a temporary session-scoped `guestToken` that is discarded when you leave), plus local-network audio receivers (such as Chromecast devices) when you choose to cast playback.
- **Credentials & local storage:** Server URLs, authentication tokens/credentials, playback settings, cached audio streams and artwork, and downloaded offline music are stored locally on your device. On Android and iOS, credentials are kept out of cloud backups.

## Permissions

- **Local Network / Nearby Wi-Fi Devices (Android/iOS):** Used solely to connect to self-hosted servers on your LAN and discover local Cast audio devices (never for location tracking).
- **Notifications / Background Audio:** Used to display media playback controls and keep audio playing while the app is in the background.
- **Siri / CarPlay / Android Auto:** Used only when you invoke voice or in-car playback commands against your own configured library.

## Contact

For privacy questions or issues, please open an issue on the [Kikite GitHub repository](https://github.com/Pulsar-DT/kikite).
