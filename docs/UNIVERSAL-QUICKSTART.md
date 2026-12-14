# Universal RTX 30/40 kit v0.4.0

For the original single RTX 3090 capture workflow in the updated kit, use [Start-3090.cmd](RTX3090.md). The steps below cover the universal workflow.

Double-click **Start-Unlock.cmd** on each Windows PC. It detects all installed NVIDIA cards and uses the RTX 30/40 catalogs, including Ti, SUPER, OEM and laptop variants. Arrays can contain 1–16 cards in any Ampere/Ada mix. The Ada-based RTX 3050 A Laptop selects Ada assets.

The built ZIP includes hash-verified read-only and transaction EFI loaders and the asset-generation tool. You need Git, Windows PowerShell 5.1 or PowerShell 7, and Internet access for the pinned source and NVIDIA inputs. Rust and Visual Studio are needed only when rebuilding the source-only ZIP. Python and a suitable CUDA-enabled PyTorch environment are needed for benchmarks and fleet tools.

## One launcher for the complete setup

1. Extract the **guided-built ZIP** into a fresh local folder. Keep the extracted folder on this PC.
2. Double-click **Start-Unlock.cmd**. Accept the normal administrator elevation prompt for this launcher.
3. The launcher lists every detected card, checks prerequisites, and reuses a verified matching package or prepares the right package automatically. Single cards and mixed arrays use the same flow.
4. Choose/confirm the dedicated FAT32 USB when asked. If no suitable USB is connected, insert one and reopen the launcher; the built package is retained. No drive is formatted.
5. Follow its probe-boot instructions. It can shut down after you explicitly type `SHUTDOWN`; otherwise exit and shut down yourself. Choose the UEFI USB in the motherboard boot menu.
6. When Windows returns, reopen **the same Start-Unlock.cmd**. It recognizes the original USB even if its letter changed, validates the probe log, and asks to stage the unlock. Then follow the second USB-boot instructions and press Space or Enter at the firmware prompt.
7. Reopen the launcher after Windows returns again. It displays EFI results for each card and stops for review if any card is incomplete or failed. EFI log checks do not prove Windows-side retention; optional benchmarks follow below.

No action switches or Python environment are needed for guided USB setup. Git is still required for the pinned source. If Git, boot prerequisites or script execution policy are missing, the launcher explains what must be resolved and stops. It does not install software, weaken security settings, change boot order or reboot without an explicit shutdown choice.

Setup state stays local and is bound to this Windows installation, card set and USB identity. Reopen the same extracted folder on the same PC. A copied/foreign state, changed package or wrong USB is refused. A changed card set gets a separate automatic work folder, retaining prior packages. Existing verified manual packages are reused when compatible.

From PowerShell, `./Unlock.ps1` starts the same guide. `./Unlock.ps1 -Action Setup -Plan` inspects readiness and saved progress without building, staging, prompting for elevation or writing state. The manual steps below are still available for scripting and fleet use.

## Prerequisites and extraction

- Windows x64, current NVIDIA driver with `nvidia-smi`, Git for Windows, and a PowerShell environment permitted to run the scripts.
- UEFI/GPT boot, CSM off/native UEFI graphics, Secure Boot off, Windows system volume fully decrypted with BitLocker protection off, and Fast Startup off. The kit reads these settings; it does not change them. Keep recovery keys and backups before changing firmware or encryption settings.
- One existing, backed-up FAT32 USB data volume per PC being prepared; 8 GB is ample. The kit does not format drives. Each node needs its own matching probe and target manifest; do not move a prepared node's USB to a different PC.
- For array benchmarks and fleet commands: Python 3.10+; benchmarks also need CUDA-enabled PyTorch exposing the required precision APIs. Use the official PyTorch installation selector and the same interpreter for stock/unlocked runs.

Download the built ZIP, its `.sha256` file and the release setup guide from the [v0.4.0 release](https://github.com/twranieri/windows-gpu-unlock-starter-kit/releases/tag/v0.4.0). In the download directory:

```powershell
Get-FileHash .\gpu-unlock-universal-v0.4.0-guided-built.zip -Algorithm SHA256
Get-Content .\gpu-unlock-universal-v0.4.0-guided-built.zip.sha256
```

Compare the hash values, then extract into a fresh local folder such as `C:\GPU-Unlock`. Open administrator PowerShell in the extracted `gpu-unlock-starter-kit` folder containing `Unlock.ps1`. If Windows has blocked the downloaded ZIP, use its Properties → Unblock before extracting. If execution policy or an organization policy prevents scripts, resolve that policy appropriately; the kit does not bypass it.

For the source-only ZIP, additionally install Visual Studio C++ Build Tools with the Windows SDK and Rust/Cargo 1.95.0, with the `x86_64-unknown-uefi` target. Those compilers are not needed by the built ZIP.

## Build and use one USB

Extract into a fresh local folder. Use the same folder and installed GPU set throughout. In administrator PowerShell:

```powershell
.\Unlock.ps1 -Action Check
.\Unlock.ps1 -Action Build -Execute
```

Build generates and verifies both loaders and the firmware families required by this PC. In the built kit it uses the verified binaries; in the source kit it compiles them. It does not write a USB or change boot settings.

Use one existing FAT32 USB data volume. Replace `E` below with its actual drive letter. The existing UEFI/GPT, Secure Boot, BitLocker and Fast Startup checks remain in place.

```powershell
.\Unlock.ps1 -Action Probe -Drive E -Execute
```

Fully shut down and choose the USB in the firmware boot menu. Let the read-only probe hand back to Windows. Then:

```powershell
.\Unlock.ps1 -Action StageUnlock -Drive E -Execute
```

Fully shut down and boot the USB again. Press Space or Enter at the unlock prompt. The loader checks the complete target set and performs each card's transaction in turn. Inspect each PCI address in `loader.log` after Windows returns.

Without `-Execute`, Build/Probe/StageUnlock show a plan. To recover, power off, remove the USB and boot Windows Boot Manager directly. The override is volatile; GPU power removal clears it. Laptop hybrid-display and runtime-power transitions have model-specific exceptions in the [published evidence](UNLOCK-EVIDENCE.md).

## Benchmark the entire array

Use your CUDA-enabled Python interpreter with `-Python` if it is not the default `python`. Save stock results before the first unlock boot:

```powershell
.\Unlock.ps1 -Action Stock -Output .\stock.json -Execute
# After the unlock boot:
.\Unlock.ps1 -Action Unlocked -Output .\unlocked.json -Execute
.\Unlock.ps1 -Action Compare -Before .\stock.json -After .\unlocked.json -Output .\comparison.json
```

All RTX cards are benchmarked sequentially. Results bind UUID, PCI address, libraries, precision controls, timing protocol and power/clock metadata. Different cards do not get compared to each other. Partial failures remain in the bundle and return a failing exit status. These are independent per-card measurements, not pooled VRAM or a distributed training benchmark.

Node identity defaults to the PC name. Use `-Node rig-01` to choose another stable name, consistently for every command. Each node has its own `.local/nodes/<name>` build directory. A changed installed GPU set needs a fresh `-WorkDirectory`, passed consistently to subsequent steps.

## Multiple nodes

For disconnected nodes, run the same commands on each PC and combine their benchmark exports:

```powershell
python .\gpu-nodes.py merge .\rig1-stock.json .\rig2-stock.json --output .\fleet-stock.json
python .\gpu-nodes.py merge .\rig1-unlocked.json .\rig2-unlocked.json --output .\fleet-unlocked.json
python .\gpu-nodes.py compare --before .\fleet-stock.json --after .\fleet-unlocked.json --output .\fleet-comparison.json
```

For existing Windows OpenSSH connections, copy this kit to each node and edit `fleet.example.json` into `fleet.json` with your actual SSH aliases, remote kit paths and USB letters. Authentication and host-key trust use your existing SSH configuration. The tool installs no SSH server, changes no host-key policy and stores no credentials.

```powershell
# Preview the remote inventory plan, then execute it:
python .\gpu-fleet.py --config .\fleet.json --output .\inventory-plan.json
python .\gpu-fleet.py --config .\fleet.json --output .\inventory.json --execute

# Build on every node; repeat with Probe and StageUnlock at the appropriate boot steps:
python .\gpu-fleet.py --config .\fleet.json --action unlock --unlock-action Build --output .\builds.json --execute

# Collect all nodes' array benchmarks:
python .\gpu-fleet.py --config .\fleet.json --action benchmark --label stock --output .\fleet-stock.json --execute
```

Each node retains its own package, probe requirement, target identities and raw results. Remote execution continues collecting other nodes after a failure, but a partial fleet cannot be presented as a complete matched comparison. Firmware boot-menu selection and the physical confirmation remain local; fleet commands do not reboot PCs.
