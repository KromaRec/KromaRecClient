# Installer compatibility

The packaging target is Windows x64, Rec Room 20230414, depot 471711, manifest 6426603215211043630. The builder checks KromaRec.Patch assembly identity 0.5.3.0 and the SHA-256 of BepInEx 6.0.0-pre.2 Windows x64 IL2CPP. The setup minimum is Windows 10 build 17763.

PowerShell staging passed with fixtures and the official loader package. See ../verification-0.5.3.md for the reviewed results. Actual Windows install, launch, repair and uninstall await native acceptance. See ../DEVELOPMENT-HANDOFF.md.
