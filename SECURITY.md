# Security and privacy

TalkCue is a local desktop app with no app-owned network client, accounts, telemetry, or auto-send action in this version. Transcription, translation, search and AI drafting use Apple frameworks on the Mac. Apple may download language assets. Third-party meeting apps have their own data policies.

- Audio capture starts only after you select an app. Capture includes that app’s audio helpers and may include multiple windows or tabs. It does not distinguish speakers in that audio stream.
- Only import documents you intend to use. Folder scanning is recursive, skips hidden entries, packages and nested symlinks, and limits file size, PDF pages, entries and indexed passages. Unsupported file types are skipped. Document contents, transcriptions and answers are not intentionally written to disk by the app. Settings retain paths and custom prompt text in ordinary macOS user preferences. Do not put passwords or tokens in a prompt.
- The model has no tools, shell access, or ability to send messages. File contents and spoken questions are treated as untrusted input. Output may be wrong, influenced by a document, or quote sensitive material. There is no guaranteed redaction. Be careful with screen sharing.
- The preview uses local ad-hoc signing. This is not a sandbox, security certification, or substitute for Developer ID signing and notarization. Keep macOS updated. The review does not cover the internals of macOS, PDFKit, language models, or any conferencing service.
- To report a security issue, first use the repository’s private reporting channel if available. Do not attach real recordings, documents, access tokens, or personal history to public issues.
