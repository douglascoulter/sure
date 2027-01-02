---
name: Sure
description: White cards with soft depth on a cool grey ground, one green accent.
colors:
  surface: "#F1F3F5"
  surface-inset: "#E8EBEE"
  container: "#ffffff"
  text-primary: "#171717"
  text-secondary: "#737373"
  success: "#078C52"
  warning: "#DC6803"
  destructive: "#F13636"
  info: "#1570EF"
typography:
  display:
    fontFamily: "Geist, system-ui, sans-serif"
    fontSize: "3.75rem"
    fontWeight: 600
    letterSpacing: "-0.025em"
    fontFeature: "tnum"
  headline:
    fontFamily: "Geist, system-ui, sans-serif"
    fontSize: "1.5rem"
    fontWeight: 600
    fontFeature: "tnum"
  title:
    fontFamily: "Geist, system-ui, sans-serif"
    fontSize: "1rem"
    fontWeight: 600
  body:
    fontFamily: "Geist, system-ui, sans-serif"
    fontSize: "0.875rem"
    fontWeight: 500
rounded:
  md: "8px"
  lg: "10px"
  xl: "12px"
components:
  card:
    backgroundColor: "{colors.container}"
    rounded: "{rounded.xl}"
  attention-row:
    rounded: "{rounded.md}"
    padding: "8px"
---

# Design System: Sure

## Overview

The familiar finance-app look, finished carefully: white cards lifted off a cool grey ground, one green accent, and color that carries data or state. Source of truth is `design/tokens/sure.tokens.json`; the values above are the light theme.

**Key Characteristics:**
- Cards separate from the ground by shadow and a faint ring, not by heavy borders.
- Green marks selection and good news. Category colors belong to data.
- Money figures are the largest thing in their card and use tabular figures.

## Colors

### Primary
- **Green** (`success`): active navigation, income, healthy budget bars, the net worth trend.

### Secondary
- **Amber** (`warning`): a budget near its limit, negative savings, uncategorized items.
- **Red** (`destructive`): over budget and overdue.
- **Blue** (`info`): links, upcoming bills, savings icon.

### Neutral
- **Cool grey ground** (`surface`), **white cards and navigation** (`container`).

### Named Rules
**The Never Color Alone Rule.** Every state also has words or an icon ("$86 over", "Overdue since").

## Typography

**Body:** Geist. **Figures in trend lines:** Geist Mono.

### Hierarchy
- **Display:** net worth (2.25rem on phones, 3.75rem from the large breakpoint).
- **Headline:** card totals and month figures.
- **Title:** card headings.
- **Body:** rows; hints are 0.75rem in secondary.

## Layout

A column of cards with a 16px gap, two columns on very wide screens when the user chooses it. Month figures stack on phones, sit three across with icons above in medium cards, and place icons beside figures in wide cards.

## Elevation & Depth

### Shadow Vocabulary
- **Dashboard card** (`shadow-border-md`): `0 1px 3px rgba(11,11,11,.08), 0 16px 32px -16px rgba(11,11,11,.24)` plus a 1px ring.
- **Other cards** (`shadow-border-xs`): `0 1px 2px rgba(11,11,11,.06), 0 4px 12px -6px rgba(11,11,11,.12)` plus a 1px ring.
- Dark theme uses black depth with a faint white ring, never a white glow.

## Shapes

12px cards, 8px rows, fully rounded bars, pills and dashboard icon chips.

## Components

- **Card:** white, 12px radius, collapsible header with a semibold title.
- **Navigation:** white rail and bottom bar; the active item has a green-tinted icon chip and green indicator.
- **Icon chip:** 36px round `DS::FilledIcon` tinted by state.
- **Budget bar:** `DS::ProgressBar`, 10px on the dashboard, green, amber or red, with a tick for where today should be.
- **Trend pill:** the net worth change on a 12% tint of its own color, text deepened toward the primary text color.
- **Chart:** 2px line with a fill fading from 18% to nothing.
- **Primary button:** stays near-black.

## Looks

Each user picks a look under Settings → Appearance, separately from light or dark. Everything else in this file describes **Standard**.

**Banknote ink** (`app/assets/tailwind/looks/banknote.css`) is a stylesheet scoped to `html[data-look="banknote"]`: Archivo type, wave-printed paper, blue-ink navigation, a teal engraved net worth card and an ink header band with a rosette on each dashboard card. Views only supply `data-look-part` hooks. To add a look, add it to `User::LOOKS`, write its stylesheet, and give it a picker swatch and wording.

- Keep figures on flat ground: linework stays in bands, margins and the corner of the net worth card.
- Do not position the net worth card; the chart tooltip would be placed against it.
- A new dashboard card takes the blue band unless the stylesheet names its ink.

## Do's and Don'ts

### Do:
- **Do** change depth and ground through tokens so the whole app moves together.
- **Do** pair color with words or an icon.

### Don't:
- **Don't** add gradients to text or colored glows to cards.
- **Don't** use green for decoration that means nothing.
- **Don't** use raw palette classes or hex values in views.
