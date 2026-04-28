---
name: Abyssal Rhythm
colors:
  surface: '#001523'
  surface-dim: '#001523'
  surface-bright: '#223c4d'
  surface-container-lowest: '#00101b'
  surface-container-low: '#011e2e'
  surface-container: '#052233'
  surface-container-high: '#112c3d'
  surface-container-highest: '#1d3749'
  on-surface: '#cbe6fc'
  on-surface-variant: '#dac0c4'
  inverse-surface: '#cbe6fc'
  inverse-on-surface: '#193344'
  outline: '#a28b8e'
  outline-variant: '#544245'
  surface-tint: '#ffb1c0'
  primary: '#ffb1c0'
  on-primary: '#5f102a'
  primary-container: '#d97088'
  on-primary-container: '#560824'
  inverse-primary: '#9b3f57'
  secondary: '#9bcdeb'
  on-secondary: '#003549'
  secondary-container: '#154e68'
  on-secondary-container: '#8dbfdc'
  tertiary: '#a0cced'
  on-tertiary: '#00344d'
  tertiary-container: '#6b96b5'
  on-tertiary-container: '#002d43'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#ffd9df'
  primary-fixed-dim: '#ffb1c0'
  on-primary-fixed: '#3f0016'
  on-primary-fixed-variant: '#7d2840'
  secondary-fixed: '#c3e8ff'
  secondary-fixed-dim: '#9bcdeb'
  on-secondary-fixed: '#001e2c'
  on-secondary-fixed-variant: '#124c65'
  tertiary-fixed: '#c8e6ff'
  tertiary-fixed-dim: '#a0cced'
  on-tertiary-fixed: '#001e2f'
  on-tertiary-fixed-variant: '#1b4b67'
  background: '#001523'
  on-background: '#cbe6fc'
  surface-variant: '#1d3749'
typography:
  display-lg:
    fontFamily: Syne
    fontSize: 48px
    fontWeight: '800'
    lineHeight: 56px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Syne
    fontSize: 32px
    fontWeight: '700'
    lineHeight: 40px
  headline-md:
    fontFamily: Syne
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
  title-lg:
    fontFamily: DM Sans
    fontSize: 20px
    fontWeight: '500'
    lineHeight: 28px
  body-lg:
    fontFamily: DM Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: DM Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  label-lg:
    fontFamily: DM Sans
    fontSize: 12px
    fontWeight: '500'
    lineHeight: 16px
    letterSpacing: 0.5px
  label-sm:
    fontFamily: DM Sans
    fontSize: 10px
    fontWeight: '300'
    lineHeight: 14px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  base: 8px
  xs: 4px
  sm: 12px
  md: 16px
  lg: 24px
  xl: 32px
  margin-edge: 20px
  gutter: 16px
---

## Brand & Style

The brand personality is immersive, tranquil, and rhythmic, capturing the sensation of being suspended in deep water at night. It is designed to evoke a sense of focus and calm, removing the "noise" of the surface world to prioritize the emotional weight of music. 

This design system utilizes a **Glassmorphic** approach layered over **Material 3** structures. It emphasizes depth through translucency and bioluminescent accents, mimicking how light behaves in a nocturnal aquatic environment. The interface should feel fluid and organic, with transitions that mimic the slow, weighted movement of water.

## Colors

The palette is anchored by deep oceanic teals and midnight blues to create a high-depth environment. The **Background (Level 0)** is reserved for the base scaffolding of the app, while **Level 1** and **Level 2** provide tonal separation for primary views and interactive containers.

The **Accent (Raspberry)** acts as a bioluminescent signal—used sparingly for primary actions, progress bars, and active states to provide a sharp, warm contrast against the cool environment. **Shadow Grey** is used for inactive elements to let them recede into the depths, while **Bright Light** ensures critical information remains legible through the "murk" of the dark UI.

## Typography

This design system uses a high-contrast typographic pairing. **Syne** is utilized for headlines and branding to provide a bold, slightly eccentric character that feels modern and artistic. Its heavy weights (700-800) create a strong visual anchor for navigation and titles.

**DM Sans** handles all functional data. It is chosen for its geometric clarity and exceptional legibility at small sizes. Light weights (300) are used for metadata like artist names or durations to keep the interface airy, while medium weights (500) provide emphasis for interactive labels and song titles.

## Layout & Spacing

The layout follows a **Fluid Grid** model optimized for mobile consumption. It uses a 4-column system for vertical feeds (playlists, albums) and a dynamic centered layout for the "Now Playing" view. 

Spacing is based on an 8px rhythmic scale. A consistent **20px side margin** is maintained across all screens to ensure content does not feel cramped against the edges of the device. Elements should utilize generous padding to maintain the "floating" feeling essential to the underwater theme.

## Elevation & Depth

Hierarchy is established through **Backdrop Blurs** and **Tonal Layering** rather than traditional drop shadows. 

1.  **Level 0 (Floor):** The base dark teal background.
2.  **Level 1 (Surface):** Slightly lighter blue, used for the main content area.
3.  **Level 2 (Float):** Cards and buttons that sit above the surface. These use a subtle 1px inner border (opacity 10% Bright Light) to simulate a light-catching edge.
4.  **Glass Layer:** The mini-player and navigation bars use a `BackdropFilter` with a 15px-20px blur and a semi-transparent fill of the Secondary Surface color (#4B7D98 at 60% opacity).

Glows are applied to the Primary Accent color for active elements (like the play button or current track indicator), creating a bioluminescent effect that suggests energy and life.

## Shapes

The shape language is soft and organic. Standard cards and content containers use a **14px radius**, providing a modern, friendly feel that avoids the harshness of sharp corners. 

The **Mini Player** and persistent floating elements use a more pronounced **18px radius** to distinguish them as high-level interactive components. Primary buttons and chips should be fully rounded (Pill-shaped) to reinforce the fluid, pebble-like aesthetic of the system.

## Components

### Buttons & Interaction
Primary buttons use the **Raspberry Accent** with white-leaning text. For the play/pause state, apply a 10px outer glow using the accent color to signify "active" energy. Secondary buttons should be "ghost" style with a Shadow Grey border.

### The Mini Player
The mini player is a floating glass element. It must feature a `BackdropFilter` to blur the content beneath it. It uses an **18px corner radius** and sits 12px above the bottom navigation bar.

### Cards & Lists
Song cards use a **Level 2 Surface** with 14px corners. Album art should have a slight 4px radius to sit comfortably within the card. List items use a "Shadow Grey" for secondary info (artist/album) and "Bright Light" for the song title.

### Tabs & Navigation
The Bottom Navigation Bar is a blurred surface. The "Active" icon is tinted in Raspberry, while "Inactive" icons use Shadow Grey. A subtle 2px Raspberry line or dot should appear beneath the active tab.

### Progress Bars
The seek bar is a thin line of Shadow Grey. The progress is indicated by the Raspberry accent, ending in a small circular handle that carries a soft glow.