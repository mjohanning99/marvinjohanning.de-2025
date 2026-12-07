---
layout: default
title: "marvinjohanning.de — Tech"
description: "This site will detail all the (or, well, most of the) tech that I use personally and also what I use to host my websites."
---

<div style="text-align: center">
	<img src="/assets/images/tech/openbsd-banner.gif"/>
</div>

# My Tech

<details class="toc" markdown="1"><summary>Table of Contents</summary>
- TOC
{:toc}
</details>

Welcome to the tech section of my website! This page gives you some information about the technology I use and the technology that powers my websites. I get new tech all the time and the information on this page will probably be outdated very quickly. I just like getting new stuff and experimenting around with it. As of late 2026 this is what everything at home looks like.

I mostly use Linux distributions on my computers. I briefly (in April 2025) dabbled with FreeBSD on desktop as well, but had a lot of trouble with it in the end so I have since abandoned that, unfortunately. I also use Proxmox for running various VMs and my NAS. I have two M-series MacBooks and two Frameworks, the Framework 12 and the Framework 13. My current main machine is the Framework 13 running CachyOS.

I am also a member of Codeberg e. V. and a bunch of other technology-related clubs!

<a href="https://freebsdfoundation.org/donate" target="_blank">
	<img src="/assets/images/tech/freebsd-donor.gif" width="50px" alt="Proud Donor" title="FreeBSD Foundation Donor" >
</a>

## Desktop and AI server

The desktop at home does double duty: it is my gaming machine and, since October 2026, also a small AI server. It has two AMD graphics cards now, a Radeon RX 9070 and a Radeon RX 7900 GRE, which together give me 32 GB of video memory. It runs on a Ryzen 7 5700X3D with 64 GB of memory and EndeavourOS with the CachyOS kernels and packages.

On it runs llama.cpp — built with the RDNA patches from my [llama.cpp work](/projects.html) — serving a 27B model and a few smaller profiles, a second engine for a larger 125B model, and ComfyUI for image generation. The machine suspends itself when no model is loaded and nobody is using it; an always-on machine at home wakes it with Wake-on-LAN when a request comes in.

- **Case**: be quiet! black tower with a glass side
- **CPU**: AMD Ryzen 7 5700X3D
- **CPU cooler**: Noctua NH-U12S
- **GPUs**: Radeon RX 9070 and Radeon RX 7900 GRE (32 GB video memory together)
- **RAM**: 64 GB DDR4 3600MHz
- **OS drive**: Crucial P3 500GB M.2
- **Game drive**: Crucial MX500 1TB SATA
- **OS**: EndeavourOS with CachyOS kernels

<details class="image">
	<summary>Photo</summary>
	<img src="/assets/images/tech/gaming-pc.jpg" alt="The desktop in its black be quiet! case with the glass side on, the Noctua cooler visible inside" />
</details>

<a href="https://endeavouros.com/" target="_blank">
	<img src="/assets/images/tech/endeavour.png" width="100px"/>
</a>

## Laptops

I have had numerous laptops over the years, most of them having been various ThinkPads. Once Apple released their first MacBook powered by Apple Silicon, I was honestly _very_ impressed by the performance and its low power usage (resulting in great battery life) which is why I ended up buying a base-model M1 MacBook Air. Since April 2026 my main machine is the Framework 13.

### Framework 13

My main machine since April 2026. A Framework 13 with a Ryzen 5 7640U and their 2.8K 120 Hz screen; I upgraded the memory from 16 GB to 32 GB DDR5-5600 and swapped the Wi-Fi card for an Intel AX210 after the MediaTek one kept dropping. It runs CachyOS with KDE Plasma on Wayland and an encrypted disk.

Most days it sits on a USB-C dock with a 27-inch 4K monitor and the lid closed, so it is as much a desktop as a laptop. It runs small local models with llama.cpp on Vulkan, plays games through Heroic with Proton, and keeps its files in step with my other machines via Syncthing.

- **RAM**: 32 GB DDR5 5600 MT/s
- **CPU**: AMD Ryzen 5 7640U
- **SSD**: 1TB Lexar SSD EQ790
- **Wi-Fi**: Intel AX210
- **OS**: CachyOS (KDE Plasma, Wayland, LUKS)

<details class="image">
	<summary>Photo</summary>
	<img src="/assets/images/tech/framework-13.jpg" alt="The Framework 13 on a desk, open" />
</details>

<a href="https://frame.work" target="_blank">
	<img src="/assets/images/tech/framework.svg" width="100px"/>
</a>

### Framework 12

The main laptop from July 2025 to April 2026, before the Framework 13 replaced it. Intel Core i3-1315U, 48 GB of memory, 1 TB SSD, Fedora 43 with KDE. It is no longer my main machine, but it still does its job.

- **RAM**: 48 GB DDR5 5200 MT/s
- **CPU**: Intel Core i3-1315U
- **SSD**: 1 TB Crucial P310
- **OS**: Fedora 43 (KDE edition)

<details class="image">
	<summary>Photo</summary>
	<img src="/assets/images/tech/framework12.jpg" alt="The Framework 12, open on a desk" />
</details>

### MacBook Pro 14" (M4)

A desktop replacement: 16 GB of memory, 512 GB, macOS. The coding agents I run on the Mac talk to the AI server at home instead of running models on the laptop itself.

<img src="/assets/images/tech/macos.png" width="30px"/>

### MacBook Air 13" (M1)

My first Apple Silicon machine, still in frequent use, with Asahi Linux installed.

<img src="/assets/images/tech/asahi.png" width="100px"/>

<details class="image">
	<summary>Photo</summary>
	<img src="/assets/images/tech/macbook-air.jpg" alt="The MacBook Air with Asahi Linux installed" />
</details>

## Servers

### Proxmox node (self-built)

My main server, built in summer 2024 as a NAS and since then grown into much more. A passively cooled Intel N100 board with 32 GB of memory in a black tower. The disks: a 512 GB NVMe for Proxmox itself, a 1 TB SATA SSD holding the disks of the machines, two 8 TB WD Red Pro drives as a ZFS mirror for the NAS, a 4 TB drive as the backup disk, and a 2 TB USB drive as an extra backup of the NAS.

Proxmox runs all the home servers side by side as small machines: the NAS itself (OpenMediaVault, on the ZFS mirror), the photo library (Immich), the git forge (Forgejo), a Matrix homeserver, Syncthing and a Minecraft server. Backups of the machines go to the NAS and to the SSD that holds their disks.

<a href="https://proxmox.com" target="_blank">
	<img src="/assets/images/tech/proxmox.svg" width="100px"/>
</a>

### The agent machine (ThinkStation P300)

An old Lenovo ThinkStation P300 (Xeon E3-1276 v3, 32 GB) that sat idle in the corner for years, now running Debian 13 and set up for agent work. It runs the coding agents and [Stellwerk](/projects.html), their web interface, in containers, and sleeps after an hour without a job, waking over ssh when something arrives.

- **CPU**: Intel Xeon E3-1276 v3 @ 3.60GHz
- **RAM**: 32 GB
- **SSD**: 1 TB SATA
- **OS**: Debian 13

<details class="image">
	<summary>Photo</summary>
	<img src="/assets/images/tech/p300.jpg" alt="The ThinkStation P300 tower" />
</details>

### Jetson Orin Nano

A small NVIDIA computer (six ARM cores, 8 GB shared memory) that runs the always-on things at home: the bridge that wakes the AI server with Wake-on-LAN, the status watch, the notes website, push notifications, Open WebUI and a SearXNG search. Some of it runs in Docker, some straight on the system. Every night its SSD is copied to the NAS.

### ThinkCentre M93p (work from home)

Used to be one of the servers until February 2026; it now works as the computer for working from home. Not powerful, but more than enough for it.

- **CPU**: Intel Core i5-4570
- **RAM**: 32 GB DDR3
- **OS**: Windows 10

<details class="image">
	<summary>Photo</summary>
	<img src="/assets/images/tech/m93p.jpg" alt="The ThinkCentre M93p small form factor" />
</details>

### Beelink Mini S12 (former Proxmox node)

A small N100 mini PC with 16 GB that was part of my Proxmox cluster for a while. It was loud and warm despite low load, so its services moved to the other machines; it stays around for experiments.

### The home network

Everything at home hangs off a FRITZ!Box 6660 Cable on a DOCSIS 3.1 line with 1000/50 Mbit/s. Behind the Proxmox host there are two more networks, one for the NAS and one for the servers, and the router knows the way to them through static routes. To reach things from outside I use Tailscale and WireGuard; the only thing reachable from the internet directly is the Minecraft server.

## Cameras and lenses

I also love photography and have a bunch of cameras and lenses, though I have sold a lot of my older ones I barely used anyway! I mainly use the Canon EOS R10 for bird photography because I am very much a fan of the automatic autofocus it has, it makes focussing on birds much easier than it was with my Canon EOS 70D I had before. The Sony α6000 I use for basically everything else and the Canon EOS-1Ds Mark II gets used only rarely because I don't actually have many lenses for it (only the one). My favourite lenses are the Sigma 18-50 mm and the Sony 50 mm (in that order). The E PZ 16–50 mm f/3.5-5.6 OSS is honestly kind of trash, don't get that one, it's just the kit lens.

### Cameras

- Sony α6000 (ILCE-6000)
- Canon EOS-1Ds Mark II
- Canon EOS R10

### Lenses

- Sigma 18–50 mm F2.8 DC DN Contemporary (Sony E-mount)
- Sony E 50 mm f/1.8 OSS
- E PZ 16–50 mm f/3.5-5.6 OSS
- Canon EF 50 mm f/1.8 STM
- Canon RF 100–400 mm f/5.6-8 IS USM

## Misc Hardware

- Kindle Oasis (10th generation). Jailbroken, running KOReader.
- LCD Steam Deck (originally 64 GB eMMC, upgraded to 512 GB SSD)
- DT 770 Pro 80 Ω Limited Edition
- SteelSeries Arctis Nova 5 Wireless Headset
- CREATIVE Pebble V3 speakers
- Audio-Technica AT-LP120XUSB
- 8Bitdo Ultimate 2.4G Wireless Controller
- Raspberry Pi Zero W
- Some random old HDDs and SSDs in a drawer
- Pixel 8a with GrapheneOS
- Nothing Phone 3a
- Too many mice and keyboards to list

# Previous Tech

My websites used to run entirely on OpenBSD and were (almost) entirely hosted using tools available in the base installation of OpenBSD, namely `acme-client`, `httpd` and `relayd`. I had a VPS running OpenBSD with `relayd` and `httpd`. Connected to this VPS via WireGuard were OpenBSD VMs on my servers at home. `relayd` handled TLS connections and load balancing, balancing the load between itself and the two VMs connected to the VPS via WireGuard. They used to run on Debian but I moved everything over to OpenBSD in March 2025 and then back to Debian in March 2026.

## OpenBSD ThinkCentre

**Old entry, decommissioned in February 2026.**

A ThinkCentre M93p I got off eBay to have a separate physical server for all of my OpenBSD stuff and to figure out how viable using OpenBSD as a VM host would be for my purposes; as it turns out, it is actually _very_ viable despite most posts on Reddit telling me otherwise. The VM functionality of OpenBSD with `vmm` / `vmd` is definitely not as advanced as something like Proxmox, but for a lot of what I need VMs for, this is _more_ than adequate, easy to configure and lightweight. Thus far, two VMs running on this server were connected to `relayd` on my VPS for load balancing (all of my websites, basically with one VM being for regular websites and the other VM having a Ruby installation).

<a href="https://openbsd.org" target="_blank">
	<img src="/assets/images/tech/puf.gif" width="100px"/>
</a>
