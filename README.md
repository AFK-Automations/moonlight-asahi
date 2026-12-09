# moonlight-asahi

[Moonlight](https://github.com/moonlight-stream/moonlight-qt) game streaming client for Apple Silicon Macs (M1/M2) running **Asahi Linux** (Ubuntu Asahi; Fedora Asahi Remix via Flatpak), built to use the Mac's **hardware video decoder (Apple AVD)**.

Stock Moonlight 6.2.0 reaches the AVD decoder on Asahi, but its bundled FFmpeg sends requests the `avd` driver can't decode. The kernel logs `avd: H0 error` / `Frame processing timed out!`, and Moonlight falls back to software decode or shows a black screen.
This project builds Moonlight 6.2.0 against a patched FFmpeg 8.1 (V4L2 request API) that decodes H.264 and HEVC on the AVD, including live NVENC streams up to 4K at 120 fps.

Status: **v0.1.1: the .deb is verified on one machine against one host** (tables below). The Flatpak is new and not yet verified.

## Verified on

| | |
|---|---|
| Client | MacBook Pro 16" M1 Pro (T6000, `apple,j316s`), built-in 3456x2234 120 Hz panel |
| OS | Ubuntu Asahi 26.04.1 LTS, GNOME 50 Wayland |
| Kernel | `7.2.0-1001-asahi-arm` (Ubuntu Asahi PPA), in-tree `apple-avd` driver 7.2.12 (no kernel patches) |
| AVD firmware | built from [AsahiLinux/avd-fw](https://github.com/AsahiLinux/avd-fw) commit `c870554` |
| Host | RTX 4070 SUPER, Apollo 0.4.6 (NVENC), wired LAN |

Other M1/M2 machines with the same kernel and firmware will probably work, and other hosts (Sunshine, other GPUs) too. That hasn't been tested.

## Live streaming (measured, 60 s per row)

| Codec | Resolution | fps requested | fps decoded and rendered | Avg decode time | Client CPU (median, % of one core) | Decode failures |
|---|---|---|---|---|---|---|
| HEVC | 1920x1080 | 120 | 118.5 | 1.5 ms | 9% | 0 |
| HEVC | 3456x2234 | 120 | 114.8 * | 4.3 ms | 10% | 0 |
| HEVC | 3840x2160 | 60 | 59.8 | 5.9 ms | 7% | 0 |
| HEVC | 3840x2160 | 120 | 107.2 * | 4.8 ms | 10% | 0 |
| H.264 | 3456x2234 | 120 | 118.5 | 5.6 ms | 10% | 0 |
| H.264 | 3840x2160 | 120 | 118.8 | 6.1 ms | 10% | 0 |

\* The host delivered only that many frames: decode fps = network fps, and the host's processing latency rose. These are limits of the host's HEVC encoder at that size, not of this client.
0% network drops, 0 kernel decoder errors in every run. Full table: [docs/evidence/stream-results.md](docs/evidence/stream-results.md).

**Recommended codec: H.264** for 120 fps at native or 4K resolution. It's the only codec that held ~119 fps there, at the same CPU. HEVC is fine at 1080p120 and 4K60 and needs less bandwidth.
Set it in Moonlight's settings (Video codec), or with `moonlight-asahi stream <host> Desktop --video-codec H.264`.

## Clip decode (bit-exact check)

Every clip in `tests/clips/` and `tests/clips/regress/` (23 clips: x264/x265 variants, multi-slice H.264, zero-padded H.264/HEVC like NVENC sends) decodes completely, bit-identical to software decode, with 0 kernel errors.
Run it yourself with `tests/decode-test.sh --referee tests/clips/*.mp4 tests/clips/regress/*`.

## Known issues / not supported

- **HDR (HEVC Main10):** the decoder accepts 10-bit, but Moonlight's renderer on this setup has no HDR support. Moonlight logs "Unable to find working decoder for format: 200" and streams SDR.
- **AV1:** the AVD has no AV1 decoder. Moonlight falls back to software (dav1d) if the host only offers AV1. Pick H.264 or HEVC.
- **VP9:** built in but untested (Moonlight doesn't use it).
- **One Moonlight at a time:** close stock Moonlight before starting moonlight-asahi (they share settings and pairing).
- **Fedora Asahi Remix:** use the Flatpak (below). Not yet verified end to end.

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

## Requirement: the AVD firmware

The `avd` kernel driver needs the free AVD firmware from [AsahiLinux/avd-fw](https://github.com/AsahiLinux/avd-fw) in `/lib/firmware/apple/avd-fw-v*-t*.bin`.
Without it the driver logs `Direct firmware load for apple/avd-fw-...bin failed` and there is no `/dev/video` device named `avd`.

By default avd-fw is built with `-Dvideo-codecs=all_free` (VP9 and AV1 only), and distributions ship it that way because H.264 and HEVC are patent-encumbered.
Moonlight streams H.264 or HEVC, so for **personal use** build the firmware with `-Dvideo-codecs=all`, after checking that this is allowed where you live.
On Fedora Asahi Remix the simplest way is to rebuild the Asahi package source ([forge.fedoraproject.org/asahi/avd-fw](https://forge.fedoraproject.org/asahi/avd-fw)) with that one option changed, and to exclude `avd-fw` from updates so the VP9-only build does not replace it.

Check that it works:

```sh
grep -H . /sys/class/video4linux/*/name          # one of them should say avd
v4l2-ctl -d /dev/videoN --list-formats-out         # should list S264 and S265
```

## Flatpak (Fedora Asahi Remix and other distributions)

`flatpak/io.github.AFK_Automations.MoonlightAsahi.yml` builds the same Moonlight + patched FFmpeg as a Flatpak on an aarch64 Asahi machine, as a normal user:

```sh
flatpak install --user flathub org.flatpak.Builder org.kde.Platform//6.11 org.kde.Sdk//6.11
flatpak run org.flatpak.Builder --user --install --force-clean build-dir \
    flatpak/io.github.AFK_Automations.MoonlightAsahi.yml
flatpak run io.github.AFK_Automations.MoonlightAsahi
```

It has its own app id, so it does not clash with the official Moonlight Flatpak, and its own settings and pairing.
Sandbox: network, Wayland/X11, audio and **all devices**. The AVD is `/dev/videoN` + `/dev/mediaN`, and Flatpak has no narrower device permission than `all`, which also exposes cameras, raw USB and input devices to this app. No home folder or host file access.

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
| FFmpeg | [Kwiboo/FFmpeg](https://github.com/Kwiboo/FFmpeg) branch `v4l2-request-n8.1` | `b57fbbe` + `patches/ffmpeg/0001-0007` |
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
| **0006** | this repo | **Live NVENC streams.** NVENC pads each CBR picture with hundreds of trailing zero bytes. The AVD firmware fails slices that end in that padding, so every live frame failed (black screen). The fix trims them (avd only); a slice can never end in a zero byte. |
| **0007** | this repo | **Multi-slice H.264.** FFmpeg read the decoder's buffer capabilities before choosing the H.264 format, missed that avd supports multi-slice ("hold capture buffer") for H.264, and sent each slice as a whole frame. Moonlight's H.264 self-test uses 4 slices, so it refused H.264. The fix re-reads the capabilities after setting the format. |

Details and raw logs: [docs/evidence/](docs/evidence/). We also tested a VA-API route ([libva-v4l2_request](https://github.com/Connorbelez/libva-v4l2_request) + Ubuntu's FFmpeg). It passes the same clips but is slower, so it isn't used. See [candidate-B.md](docs/evidence/candidate-B.md).

## Credits

- [Asahi Linux](https://asahilinux.org/): the `apple-avd` driver, firmware tooling and the whole platform.
- [Kwiboo](https://github.com/Kwiboo/FFmpeg): FFmpeg V4L2 request API hwaccel.
- [aquarat](https://github.com/aquarat/apple-avd-driver): AVD FFmpeg patches, driver analysis and notes.
- [Connorbelez / omarchy-m1-video](https://github.com/Connorbelez/libva-v4l2_request): VA-API driver with AVD fixes, used as a reference.
- [moonlight-stream](https://github.com/moonlight-stream/moonlight-qt): Moonlight.

## License

GPL-3.0, same as Moonlight. See [LICENSE](LICENSE). FFmpeg is built under LGPL-2.1+ (no GPL components enabled).
