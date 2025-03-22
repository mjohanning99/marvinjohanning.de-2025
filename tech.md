---
layout: default
title: "marvinjohanning.de — Tech"
---

# My tech (and that which powers my sites)
This site will detail all the (or, well, most of the) tech that I use personally and also what I use to host my websites. My websites are fully running on OpenBSD and (almost) entirely hosted using tools available in the base installation of OpenBSD, namely `acme-client`, `httpd` and `relayd`. I have a VPS from [obsda.ms](https://obsda.ms) running OpenBSD with `relayd` and `httpd`. Connected to this VPS via WireGuard are the OpenBSD VM on the mini PVE node and the OpenBSD ThinkCentre. `relayd` handles TLS connections and load balancing, balancing the load between itself and the two VMs connected to the VPS via WireGuard. 

## Desktop
<ul>
    <li><b>Case</b>: ASUS Prime AP201 (white)</li>
    <li><b>CPU</b>: AMD Ryzen 7 5700X3D</li>
    <li><b>CPU cooler</b>: Noctua NH-U12S</li>
    <li><b>GPU</b>: Radeon RX 7900 GRE (Powercolor Hellhound)</li>
    <li><b>RAM</b>: Corsair Vengeance LPX 32GB (2 x 16GB) DDR4 3600MHz C18</li>
    <li><b>OS drive</b>: Crucial P3 500GB M.2</li>
    <li><b>Game drive</b>: Crucial MX500 1TB SATA</li>
    <li><b>OS</b>: EndeavourOS</li>
</ul>

## Laptops
<ul>
    <li>14" M4 MacBook Pro (2024). 16 GB / 512 GB. Running macOS</li>
    <li>13" M1 MacBook Air (late 2020). 8 GB / 256 GB. Running Asahi Linux</li>
    <li>Lenovo ThinkPad W520. 24 GB / 512 GB. i7-2760QM. Running Windows 10 (currently used for work)</li>
</ul>

## Servers
Average power consumption of all servers combined is around 70 W with the main PVE Node using around 30 W, the mini PVE node using 10-15 W and the ThinkCentre using around 20-30 W on average. These are measurements from a wattmetre to which all nodes are connected. 

### Main PVE Node (self-built)
<ul>
    <li><b>RAM</b>: Corsair Vengeance LPX 32GB (1x32GB) DDR4 3000MHz C16</li>
    <li><b>CPU</b>: Intel Processor N100 (soldered to motherboard)</li>
    <li><b>Motherboard</b>: ASRock N100M Intel Q-Core N100 1xDDR4 2xSATA G-LAN</li>
    <li><b>PSU</b>: 400 Watt be quiet! Pure Power 11 Non-Modular 80+ Gold</li>
    <li><b>OS drive</b>: 512GB Lexar NM620 M.2 PCIe 3.0 x4 3D-NAND TL (LNM620X512G-RNNN)</li>
    <li><b>NAS drives</b>: 2 x SEAGATE EXOS 7E10 ST4000NM000B 4TB 7.2K RPM SATA 3.5“ (OEM)</li>
    <li><b>Backup drive</b>: Seagate Barracuda ST3000DM001 3TB 7.2K RPM SATA 3.5”</li>
    <li><b>Case</b>: Chieftec Cube case with two fans (one intake for the HDD bays and one exhaust at the top)</li>
    <li><b>OS</b>: Promox VE</li>
    <li><b>VMs / LXCs</b>: OpenMediaVault, OPNsense, Immich, Pi-Hole, Ente Auth, Gitea, Nextcloud</li>
</ul>

### Mini PVE Node (Beelink mini PC)
<ul>
    <li><b>Model</b>: Beelink Mini S12</li>
    <li><b>RAM</b>: Unknown brand, 16 GB DDR4.</li>
    <li><b>CPU</b>: Intel Processor N100 (soldered to motherboard)</li>
    <li><b>OS drive</b>: Unknown brand, 512 GB.</li>
    <li><b>OS</b>: Promox VE</li>
    <li><b>VMs / LXCs</b>: Unbound, Syncthing, Kiwix, XMPP, Navidrome, OpenBSD (Websites)</li>
</ul>

### OpenBSD ThinkCentre
<ul>
    <li><b>Model</b>: Lenovo ThinkCenter M93p SFF</li>
    <li><b><b>RAM</b></b>: Corsair PC3-12800K, 4 x 8 GB SODIMM (32 GB in total)</li>
    <li><b>CPU</b>: Intel Core i5-4570 (TDP 84 W!)</li>
    <li><b>OS drive</b>: SanDisk SSD X300, SATA, 256 GB</li>
    <li><b>VM drive</b>: Silicon Power A55, SATA, 1 TB.</li>
    <li><b>OS</b>: OpenBSD 7.6</li>
    <li><b>VMs</b>: Websites, DokuWiki, Ruby</li>
</ul>


## Misc
<ul>
    <li>Kindle Oasis (10th generation). Jailbroken, running KOReader</li>
    <li>iPhone 15 Pro 128 GB</li>
</ul>