## Local development on 0.10.7

Follow the isolated network and hosts setup in ../README.md. Enter http://ns.rec.test:8080 as the discovery origin and leave Match blank. Existing configuration takes precedence during updates. Use the HTTPS procedure below for public services.

# Existing installation

1. Keep the authorized 20230414 directory. Start the updated Launcher 0.3.0. Select the folder in Settings, leave the optional record field empty or select a trusted export, save and verify the installation. Local file matching is separate from licensing.
2. Use Client to install or repair the official pinned IL2CPP loader from a local ZIP. If the corresponding Interop already exists, retain it. Otherwise generate it through the supported platform start and close the game before continuing.
3. Review HTTPS discovery and set the reachable Luxon endpoint, region and UUID. Use Install or repair to compile from genuine local wrappers. Existing user configuration is preserved. Apply server URLs creates a separate config backup.
4. Alternatively, build the Inno installer according to ../BUILDING.md. Close the game and launcher. Run Setup and choose the existing directory directly. It checks local game headers and generated wrappers. When packaged with trusted depot hashes, it also compares the four core files. Setup installs the verified loader when needed and writes the checked DLL and receipt. It creates no direct game shortcuts. Remove obsolete shortcuts from older installations if necessary.
5. Verify the installed version and digest. Use the matching launcher for Play. The authorized Steam registration must point to this directory. Nothing in Setup supplies platform credentials or starts the game.

## Repair and rollback

Repeat Setup on the same folder for installer-owned components. Conflicting external loader files require the correct pinned versions. Launcher rollback restores the last valid backed-up managed DLL and receipt. A manually installed DLL may have only a byte backup. An older version requires a compatible launcher. Keep a separate config backup. Inno and Launcher use distinct locks, so run one at a time.

Windows uninstall removes Setup-owned files. Verify that existing external loader files, config and user data survive on a disposable copy before relying on the native uninstall path. See ../NATIVE-TESTING.md.
