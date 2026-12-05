# Published RTX 30/40 unlock evidence

The 73 PCI IDs match the current NVIDIA table checked on 2026-12-05 (48 RTX 30-branded and 25 RTX 40-branded). The kit routes by PCI ID and architecture, including the Ada-based RTX 3050 A Laptop. Models and subsystem-specific names are retained in the catalogs.

The machine-readable [index](../unlock-evidence.json) covers every catalog entry. It links to device sections and their underlying reports where located. Related reports include negative outcomes and platform-specific retention problems; family coverage is labelled separately. These are external reports, not new hardware results from this kit.

## Results that informed this integration

| Hardware | Published result | Source |
|---|---|---|
| RTX 3090 | Existing matched stock/unlocked measurements retained unchanged | [Your original data](../research/originating-rtx3090/PACKAGE.txt) |
| RTX 3080 Ti ×4 | Windows four-card transaction and OS-side readback report | [Issue 312](https://github.com/physicsdolphin/nv-uefi-unlocker/issues/312) |
| RTX 3090 ×2 | Application measurements on a two-card X99 system | [Discussion 96](https://github.com/physicsdolphin/nv-uefi-unlocker/discussions/96) |
| RTX 4060 Ti ×2 | Board-specific Windows AD106 implementation | [ZeroHackz](https://github.com/ZeroHackz/gpu-unlock-windows) |
| RTX 3050 6GB Laptop | Windows result with loss on S3/S5 | [Issue 188](https://github.com/physicsdolphin/nv-uefi-unlocker/issues/188) |
| RTX 3060 12GB GA104 | Matched sustained BF16 and output-integrity report | [Discussion 253](https://github.com/physicsdolphin/nv-uefi-unlocker/discussions/253) |
| RTX 3060 Ti | Per-precision stock/unlocked report | [Issue 199](https://github.com/physicsdolphin/nv-uefi-unlocker/issues/199) |
| RTX 3070 Ti | Windows retained-state and tensor measurements | [Issue 194](https://github.com/physicsdolphin/nv-uefi-unlocker/issues/194) |
| RTX 4070 | Windows retained-state report | [Issue 305](https://github.com/physicsdolphin/nv-uefi-unlocker/issues/305) |
| RTX 4090 | Register-level Ada and instruction-rate evidence | [Technical report](https://github.com/JustAResearcher/gpu-unlock-ada/blob/main/rtx4090-register-report.md) |

## Complete catalog coverage

| PCI device | Model | Indexed evidence |
|---|---|---|
| `2203` | GeForce RTX 3090 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-9) |
| `2204` | GeForce RTX 3090 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-9) |
| `2206` | GeForce RTX 3080 10GB | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-9) |
| `2207` | GeForce RTX 3070 Ti | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2208` | GeForce RTX 3080 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-9) |
| `220a` | GeForce RTX 3080 12GB | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-9) |
| `2216` | GeForce RTX 3080 10GB LHR | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-9) |
| `2414` | GeForce RTX 3060 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-10b) |
| `2420` | GeForce RTX 3080 Ti Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-10) |
| `2460` | GeForce RTX 3080 Ti Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2482` | GeForce RTX 3070 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-11) |
| `2484` | GeForce RTX 3070 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-11) |
| `2486` | GeForce RTX 3060 Ti | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2487` | GeForce RTX 3060 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-11) |
| `2488` | GeForce RTX 3070 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-11) |
| `2489` | GeForce RTX 3060 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-11) |
| `249c` | GeForce RTX 3080 Laptop GPU / GeForce RTX 3060 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `249d` | GeForce RTX 3070 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-12) |
| `24a0` | GeForce RTX 3070 Ti Laptop GPU / GeForce RTX 3060 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-12) |
| `24c7` | GeForce RTX 3060 | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `24c9` | GeForce RTX 3060 Ti | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `24dc` | GeForce RTX 3080 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `24dd` | GeForce RTX 3070 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `24e0` | GeForce RTX 3070 Ti Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2503` | GeForce RTX 3060 | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2504` | GeForce RTX 3060 | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2507` | GeForce RTX 3050 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-13) |
| `2508` | GeForce RTX 3050 OEM | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2520` | GeForce RTX 3060 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2521` | GeForce RTX 3060 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2523` | GeForce RTX 3050 Ti Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2544` | GeForce RTX 3060 | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2560` | GeForce RTX 3060 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-13) |
| `2563` | GeForce RTX 3050 Ti Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2582` | GeForce RTX 3050 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-14) |
| `2584` | GeForce RTX 3050 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-14) |
| `25a0` | GeForce RTX 3050 Ti Laptop GPU / GeForce RTX 3060 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `25a2` | GeForce RTX 3050 Laptop GPU / GeForce RTX 3050 Ti Laptop GPU / GeForce RTX 3060 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-14) |
| `25a5` | GeForce RTX 3050 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `25ab` | GeForce RTX 3050 4GB Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `25ac` | GeForce RTX 3050 6GB Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `25e0` | GeForce RTX 3050 Ti Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `25e2` | GeForce RTX 3050 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `25e5` | GeForce RTX 3050 Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `25ec` | GeForce RTX 3050 6GB Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2822` | GeForce RTX 3050 A Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `28a3` | GeForce RTX 3050 A Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `28e3` | GeForce RTX 3050 A Laptop GPU | [family route](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#routing) |
| `2684` | GeForce RTX 4090 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-8) |
| `2685` | GeForce RTX 4090 D | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-8) |
| `2689` | GeForce RTX 4070 Ti SUPER | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-8) |
| `2702` | GeForce RTX 4080 SUPER | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-7) |
| `2704` | GeForce RTX 4080 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-7) |
| `2705` | GeForce RTX 4070 Ti SUPER | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-7) |
| `2709` | GeForce RTX 4070 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-7) |
| `2717` | GeForce RTX 4090 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-7) |
| `2757` | GeForce RTX 4090 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-7) |
| `2782` | GeForce RTX 4070 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-6) |
| `2783` | GeForce RTX 4070 SUPER | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-6) |
| `2786` | GeForce RTX 4070 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-6) |
| `2788` | GeForce RTX 4060 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-6) |
| `27a0` | GeForce RTX 4080 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-6) |
| `27e0` | GeForce RTX 4080 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-6) |
| `2803` | GeForce RTX 4060 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-4) |
| `2805` | GeForce RTX 4060 Ti | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-4) |
| `2808` | GeForce RTX 4060 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-4) |
| `2820` | GeForce RTX 4070 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-5) |
| `2860` | GeForce RTX 4070 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-5) |
| `2882` | GeForce RTX 4060 | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-2) |
| `28a0` | GeForce RTX 4060 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-2) |
| `28a1` | GeForce RTX 4050 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-3) |
| `28e0` | GeForce RTX 4060 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-1) |
| `28e1` | GeForce RTX 4050 Laptop GPU | [device section](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/docs/compatibility.en.md#device-2) |

## Implementation choices

The execution backend remains the reviewed Rust UEFI source pinned by `rtx/engine.json`, expanded to a bounded 16-card target set. The existing loader already performs sequential per-card transactions and family asset selection. This change extends the manifest and host contracts together rather than substituting board-specific BAR or PROM constants from someone else’s machine.

The retired CachyOS package transport is replaced by the permanent Arch archive with SHA-256 `c3367ff68632ac7daf6ca50ef7cbdd1cb5d09f7fe0b26125b312c73e52a34cf4`, as documented in [upstream’s maker](https://github.com/physicsdolphin/nv-uefi-unlocker/blob/fb0fedf4374d62f4aa1ef8e6899e3321c8bde8be/release/make-usbroot.sh). Extracted firmware continues through the existing content checks. No PCI or transaction guard is removed.

Sixteen-card capacity is software-tested. Published four-card results establish a useful upstream array precedent, not a claim that every 16-card platform has been physically exercised. Laptop hybrid graphics, eGPU bridges and power-off/hibernate can clear the volatile state; consult the linked per-device exceptions.
