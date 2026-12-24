## JTS Quest Tracker 3.2.0

### New
- **EllesmereUI and Naowh Forever skins.** Two new looks in General > Look, made to sit next to those addons.
  - **EllesmereUI:** a flat near-black panel with a thin line along the top, and the header and zone names in the accent colour. If you have EllesmereUI, the accent colour and font come from your EllesmereUI theme and change along with it. Without it, it uses EllesmereUI's default colours.
  - **Naowh Forever:** a dark square panel with a 1px border, and zone names in the accent colour. With Naowh Forever installed, the colours and font come from the theme you picked there (Naowh, Midnight, Slate and the rest). Without it, it uses Naowh Forever's default colours.
  - Both have their own Panel Opacity. Your own Font, Accent Color and other colours still win over the skin's.
- **Focus button.** A small arrow in front of each quest focuses it with one click, and lights up on the focused quest. Middle-click still works. Turn it off in Questing > Quest Focus.
- **Colors page.** Every colour in the settings is in one place now, with a **Reset Colors** button that leaves everything else alone. The focused quest highlight has its own colour and opacity.
- **Your colours in Modern and Minimal.** The header, zone and background colours you pick work in those skins too. If you've never changed them, nothing looks different.
- **Resize in Edit Mode, live.** The tracker changes size as you drag, not only when you let go.

### Fixed
- TomTom's arrow goes away when you stop focusing a quest, focus one without a known location, or turn it in, instead of pointing at the old one. (With TomTom Waypoint When Focusing on. Waypoints you set by hand stay.)
- Clicking a tracked recipe loads the profession window first, like WoW's own tracker does, and picks the recipe in the window if it's already open. Recipes you can't make yourself open in the inspect window.
- A damaged colour in a saved or imported profile no longer stops the tracker from drawing.

### Thanks
The ideas for the focus button, the Colors page, colours in Modern, live resizing, clearing the TomTom arrow and opening recipes in an open window came from **YourExBestFriend**'s fork, JTS Questie Hook Fix. They were written again for this version.

The EllesmereUI skin's look and colours come from **Ellesmere**'s [EllesmereUI](https://www.curseforge.com/wow/addons/ellesmereui) and its quest tracker, and the Naowh Forever skin's colour palettes and font from **Naowh**'s [Naowh Forever](https://github.com/naowh-gaming/NaowhForever). Thank you both. The skins aren't made, endorsed or supported by Ellesmere or Naowh, and include none of their code or files, so please report problems with them here.

The welcome screen shows what's new when you log in.

### Found a bug?
Type `/jtsqt bug` in game, copy the report, and [open an issue](https://github.com/jamesthespud/JTS_Quest_Tracker/issues) with it.

JTS Quest Tracker is a fork of Butter Quest Tracker by Butter Cookie Kitkat (MIT). It's not made, endorsed or supported by the original author.
