# Lab 01: Install and baseline

## Goals
- Install Server 2025 as both Server Core and Desktop Experience
- Compare footprint (disk, RAM, running services)
- Apply a baseline config: hostname, static IP, time zone, updates

## Log
### 2026-11-12
- Created `winserver25` in VirtualBox. I meant to install the Desktop Experience, but the wrong OS Edition option gave me **Server Core**.
- Built a second VM, `winserver25_gui`, with the **Desktop Experience**. I'm **keeping the Core VM** to use later.
- Details and comparison: [notes/core-vs-desktop-experience.md](../../notes/core-vs-desktop-experience.md)

## Status
Closed on 2026-12-14. The footprint comparison (disk, RAM, services) moved to the Later list in the main README.
