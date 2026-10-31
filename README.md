# moonlight-asahi

[Moonlight](https://github.com/moonlight-stream/moonlight-qt) game streaming client for Apple Silicon Macs running **Ubuntu Asahi**, built to use the Mac's **hardware video decoder (Apple AVD)**.

Stock Moonlight 6.2.0 reaches the AVD decoder on Asahi, but its bundled FFmpeg sends requests the `avd` driver can't decode. The kernel logs `avd: H0 error` / `Frame processing timed out!` and Moonlight falls back to software decode.
This project builds Moonlight 6.2.0 against a patched FFmpeg 8.1 (V4L2 request API) that decodes H.264 and HEVC on the AVD, bit-identical to software decode.

Status: **v0.1.0: clip decode verified. Live streaming not yet measured** (see [What is not verified](#what-is-not-verified)).

## Verified on

Exactly one configuration so far:

| | |
|---|---|
| Machine | MacBook Pro 16" M1 Pro (T6000, `apple,j316s`) |
| OS | Ubuntu Asahi 26.04.1 LTS, GNOME 50 Wayland |
| Kernel | `7.2.0-1001-asahi-arm` (Ubuntu Asahi PPA), in-tree `apple-avd` driver 7.2.12 (no kernel patches) |
| AVD firmware | built from [AsahiLinux/avd-fw](https://github.com/AsahiLinux/avd-fw) commit `c870554` |

Other M1/M2 machines with the same kernel and firmware will probably work. That hasn't been tested.

## What works (measured)

Decode of test clips through the packaged FFmpeg (`/opt/moonlight-asahi/bin/ffmpeg -hwaccel v4l2request`, from [docs/evidence/stream-results.md](docs/evidence/stream-results.md)):

| Codec | Clip | Frames | Decode speed | Kernel avd errors | Matches software decode |
|---|---|---|---|---|---|
| H.264 | 1280x720, 30 fps | 90/90 | 677 fps | 0 | 90/90 frames bit-identical |
| HEVC Main | 1920x1080, 60 fps | 180/180 | 731 fps | 0 | 180/180 bit-identical |
| HEVC Main | 1280x720 Annex-B elementary stream (as Moonlight receives it) | 60/60 | 954 fps | 0 | 60/60 bit-identical |

Speeds are wall-clock and include process startup. Moonlight's own startup decoder test selects `hevc_v4l2request` on the `avd` driver with zero-copy DRM_PRIME output ("FFmpeg-based video decoder chosen", 0 kernel errors).

## What does not work / is not verified

<a name="what-is-not-verified"></a>

- **Live streaming has not been measured yet.** The test machine wasn't paired with a host when v0.1.0 was built, so there are no CPU, latency or frame-drop numbers. Results will be added to `docs/evidence/`.
- **HDR (HEVC Main10) streams**: the decoder accepts 10-bit, but Moonlight's renderer on this setup has no HDR support, so Moonlight disables HDR. Stream SDR.
- **AV1**: the AVD has no AV1 decoder. Moonlight falls back to software (dav1d) if the host only sends AV1. Choose HEVC or H.264.
- **VP9**: built in, but not tested (Moonlight doesn't use it).
- **Fedora Asahi Remix**: not packaged yet (planned for v2).

## Install

On Ubuntu Asahi (arm64):

```sh
curl -fsSL https://raw.githubusercontent.com/AFK-Automations/moonlight-asahi/main/install.sh | bash
```

This downloads the latest `.deb` from Releases and installs it with apt, which pulls in the runtime libraries.
Everything goes into `/opt/moonlight-asahi`, plus a launcher `moonlight-asahi` and an app-grid entry **"Moonlight (Asahi HW decode)"**.
A stock `moonlight-qt` install is not touched. Both use the same settings and pairing (`~/.config/Moonlight Game Streaming Project/`).

Uninstall: `sudo apt remove moonlight-asahi`.

To check that hardware decode is in use, start a stream from a terminal (`moonlight-asahi`) and look for:

```
Using V4L2 media driver avd (7.2.12) for S265
```

## Build from source

```sh
git clone https://github.com/AFK-Automations/moonlight-asahi
cd moonlight-asahi
./build.sh --deps      # installs apt build dependencies (packaging/build-deps.txt), then builds
./install.sh           # installs dist/moonlight-asahi_<ver>_arm64.deb
```

`build.sh` fetches upstream sources into `src/` at pinned commits, applies `patches/`, builds FFmpeg and Moonlight, and writes `dist/moonlight-asahi_<ver>_arm64.deb`. It takes about 3 minutes on an M1 Pro.

| Component | Source | Pinned |
|---|---|---|
| FFmpeg | [Kwiboo/FFmpeg](https://github.com/Kwiboo/FFmpeg) branch `v4l2-request-n8.1` | `b57fbbe` + `patches/ffmpeg/0001-0005` |
| Moonlight | [moonlight-stream/moonlight-qt](https://github.com/moonlight-stream/moonlight-qt) | tag `v6.2.0` (`de2467e`), unmodified |

Test the decoder on your machine:

```sh
tests/decode-test.sh /opt/moonlight-asahi/bin/ffmpeg v4l2request
```

It prints PASS when all frames decode, the AVD path is used, and the kernel logs no `avd` errors.

## How the AVD path works

The Apple AVD is a *stateless* decoder exposed through the Linux V4L2 request API (`/dev/videoN`, driver name `avd`).
User space parses the bitstream itself and sends, per frame, the slice data plus parsed SPS/PPS/slice parameters as V4L2 controls.
The decoded frame comes back as a dma-buf (DRM_PRIME), which Moonlight imports straight into EGL/Vulkan with no copy.

FFmpeg mainline has no V4L2 request support yet. Kwiboo's branch adds it, and these patches adapt it to the AVD:

| Patch | From | What it does |
|---|---|---|
| 0001, 0002 | [aquarat/apple-avd-driver](https://github.com/aquarat/apple-avd-driver) | Cacheable CAPTURE buffers and no needless cache clean (much faster CPU readback) |
| 0003, 0004 | aquarat | Vulkan import of multi-plane NV12/P010 DRM frames, and a plane-offset workaround for Mesa's Honeykrisp driver |
| **0005** | this repo | **HEVC fix.** The `avd` driver expects each slice's `bit_size` to cover the whole slice NAL and `data_byte_offset` to be relative to that slice. Kwiboo's code sent a data-only size and a buffer-relative offset, so every HEVC picture (even intra-only) hung the firmware. Applied only when the driver is `avd`. |

Details and raw logs: [docs/evidence/](docs/evidence/). We also tested a VA-API route ([libva-v4l2_request](https://github.com/Connorbelez/libva-v4l2_request) + Ubuntu's FFmpeg). It passes the same clips but is slower, so it isn't used. See [candidate-B.md](docs/evidence/candidate-B.md).

## Credits

- [Asahi Linux](https://asahilinux.org/): the `apple-avd` driver, firmware tooling and the whole platform.
- [Kwiboo](https://github.com/Kwiboo/FFmpeg): FFmpeg V4L2 request API hwaccel.
- [aquarat](https://github.com/aquarat/apple-avd-driver): AVD FFmpeg patches, driver analysis and notes.
- [Connorbelez / omarchy-m1-video](https://github.com/Connorbelez/libva-v4l2_request): VA-API driver with AVD fixes, used as a reference.
- [moonlight-stream](https://github.com/moonlight-stream/moonlight-qt): Moonlight.

## License

GPL-3.0, same as Moonlight. See [LICENSE](LICENSE). FFmpeg is built under LGPL-2.1+ (no GPL components enabled).
