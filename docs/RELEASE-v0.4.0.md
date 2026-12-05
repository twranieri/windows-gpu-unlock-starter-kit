The experimental universal kit adds 1–16 RTX 30/40 GPUs per Windows node, mixed Ampere/Ada arrays, and multi-node workflows while retaining the simple Check → Build → Probe → StageUnlock sequence.

## Download and install

Download **gpu-unlock-universal-v0.4.0-built.zip**, its `.sha256` file, and **SETUP-v0.4.0.md** below. The built kit includes the verified EFI probe, transaction loader and asset-generation tool; Rust/Visual Studio installation is unnecessary for that package. The source ZIP is provided separately.

Check the downloaded ZIP with `Get-FileHash .\gpu-unlock-universal-v0.4.0-built.zip -Algorithm SHA256`, compare it to the `.sha256` file, then extract to a fresh local directory. Read SETUP-v0.4.0.md before the first USB boot.

```powershell
.\Unlock.ps1 -Action Check
.\Unlock.ps1 -Action Build -Execute
# Replace E with your actual dedicated FAT32 USB data-volume letter:
.\Unlock.ps1 -Action Probe -Drive E -Execute
# Fully power off, boot the USB probe, and return to Windows before continuing:
.\Unlock.ps1 -Action StageUnlock -Drive E -Execute
```

Fully power off and boot the USB again; press Space or Enter at the unlock prompt. Inspect the result for each PCI address in `loader.log` after Windows returns. Save stock benchmarks before the first unlock boot.

## Changes

- Covers the existing complete 73-ID catalog: 48 RTX 30-branded and 25 RTX 40-branded IDs, including the Ada-based RTX 3050 A Laptop routing.
- Expands the exact target-set contract, inventory, media checks and benchmark selection to 1–16 cards per node.
- Adds `Unlock.ps1`, per-node packages/results, matched array comparisons, export merging and SSH fleet orchestration.
- Adds a published-report index for every catalog entry, separating located device sections from family-level evidence. Original RTX 3090 data is preserved unchanged.
- Replaces the retired CachyOS firmware transport with the hash-pinned permanent Arch archive.
- Provides verified prebuilt tools; NVIDIA firmware is generated and checked locally, not distributed in these ZIPs.

## Validation and evidence limits

Both EFI variants and the native asset tool compiled. Full package construction and both Ampere/Ada firmware-generation paths passed pinned content checks. 72 Python tests, 124 Rust simulator tests, PowerShell contracts, exact-source verification and packaged checksums passed locally; the release workflow repeats the Python/PowerShell and packaging checks.

This is an **experimental prerelease**. Other users' successful hardware reports support the underlying method, including a four-card RTX 3080 Ti example, but do not establish physical success for this exact build on every catalog card, motherboard or 16-card topology. No new physical boot or real SSH deployment was performed for this integration. Hybrid graphics, runtime power removal, sleep and eGPU handoff can affect retention. Related successes and failures are linked in `docs/UNLOCK-EVIDENCE.md` and `unlock-evidence.json`.

Each PC's package binds the detected PCI address/device/subsystem set and selects the required firmware families. The loader reads live memory geometry. It uses shared guarded transaction paths; it does not synthesize new firmware support or clone the originating RTX 3090's hardware constants.

For recovery, fully power off, remove the USB and boot Windows Boot Manager directly. Keep the existing UEFI, Secure Boot, BitLocker, Fast Startup, probe and confirmation checks in place.
