# Build and distribute TalkCue

Requires Apple Silicon, macOS 27 or later and full Xcode with a compatible macOS SDK. Set DEVELOPER_DIR if Xcode is not in its standard location.

1. Build from the standalone project root with `zsh build.zsh`. The resulting app is in `.build/TalkCue.app`. No downloaded packages or API keys are needed for the build.
2. Run `zsh tests/check.zsh`. Add `--speech --model --languages` to exercise installed Apple services. Missing language packs are reported as skipped.
3. Run `zsh scripts/package.zsh` for a local DMG. The preview is intentionally labeled as such. Verify and mount the image read-only, then check the app signature and the bundled examples. A successful ad-hoc signature check does not establish developer identity.
4. For a notarized release, build with a **Developer ID Application** identity in TALKCUE_SIGN_IDENTITY (the build script enables Hardened Runtime and a secure timestamp). Create the image, give it a release filename, sign the final DMG with Developer ID, submit it using `xcrun notarytool` and wait for Accepted. Staple and validate the ticket with `xcrun stapler`. Verify Gatekeeper acceptance and install the browser-downloaded DMG on a clean compatible Mac before labeling it a stable release. Keep credentials in your keychain or CI secret store.
5. Use a prerelease tag and disclose the missing notarization for ad-hoc previews. Tag the audited source and attach the final DMG and its SHA-256 checksum to GitHub Releases. Point the README at that actual release and update its availability notice. Publish only this standalone project. Keep build output, user preferences, personal documents, signing material and local audit artifacts outside Git. Choose a license before describing the project as open source.

[Apple’s distribution guide](https://developer.apple.com/macos/distribution/) · [GitHub Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)
