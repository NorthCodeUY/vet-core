

apps/web-client/src/pages/productodetalle/
├── 📄 ProductoDetallePage.tsx                # Orquestador principal de la vista
├── 📁 sessions/                              # Sub-secciones modulares del formulario
│   ├── 📄 DetalleHeaderSession.tsx           # Barra superior fija (Volver + Título + Compartir)
│   ├── 📄 DetalleGallerySession.tsx          # Galería principal interactiva + Miniaturas
│   ├── 📄 DetalleInfoSession.tsx             # Nombre, Precio, Stock Badge y Descripción
│   ├── 📄 DetalleSubcategoriasSession.tsx    # Chips de subcategorías e insignias de temporada
│   ├── 📄 DetalleVariantesSession.tsx        # Selector de talles/colores y stock por variante
│   └── 📄 DetalleBottomBarSession.tsx        # Barra flotante inferior fija (WhatsApp + Comprar/Agregar)








---
name: Petroleum Emerald Retail Engine
colors:
  surface: '#f8f9ff'
  surface-dim: '#cbdbf5'
  surface-bright: '#f8f9ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#eff4ff'
  surface-container: '#e5eeff'
  surface-container-high: '#dce9ff'
  surface-container-highest: '#d3e4fe'
  on-surface: '#0b1c30'
  on-surface-variant: '#45464d'
  inverse-surface: '#213145'
  inverse-on-surface: '#eaf1ff'
  outline: '#76777d'
  outline-variant: '#c6c6cd'
  surface-tint: '#565e74'
  primary: '#000000'
  on-primary: '#ffffff'
  primary-container: '#131b2e'
  on-primary-container: '#7c839b'
  inverse-primary: '#bec6e0'
  secondary: '#006c4a'
  on-secondary: '#ffffff'
  secondary-container: '#82f5c1'
  on-secondary-container: '#00714e'
  tertiary: '#000000'
  on-tertiary: '#ffffff'
  tertiary-container: '#2a1700'
  on-tertiary-container: '#b87500'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#dae2fd'
  primary-fixed-dim: '#bec6e0'
  on-primary-fixed: '#131b2e'
  on-primary-fixed-variant: '#3f465c'
  secondary-fixed: '#85f8c4'
  secondary-fixed-dim: '#68dba9'
  on-secondary-fixed: '#002114'
  on-secondary-fixed-variant: '#005137'
  tertiary-fixed: '#ffddb8'
  tertiary-fixed-dim: '#ffb95f'
  on-tertiary-fixed: '#2a1700'
  on-tertiary-fixed-variant: '#653e00'
  background: '#f8f9ff'
  on-background: '#0b1c30'
  surface-variant: '#d3e4fe'
typography:
  headline-xl:
    fontFamily: Plus Jakarta Sans
    fontSize: 40px
    fontWeight: '700'
    lineHeight: 48px
    letterSpacing: -0.02em
  headline-xl-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 30px
    fontWeight: '700'
    lineHeight: 38px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 32px
    fontWeight: '700'
    lineHeight: 40px
    letterSpacing: -0.015em
  headline-lg-mobile:
    fontFamily: Plus Jakarta Sans
    fontSize: 24px
    fontWeight: '700'
    lineHeight: 32px
    letterSpacing: -0.015em
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 22px
    fontWeight: '600'
    lineHeight: 28px
  headline-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 18px
    letterSpacing: 0.01em
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.02em
  label-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 10px
    fontWeight: '700'
    lineHeight: 12px
    letterSpacing: 0.04em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-sm: 0.75rem
  margin: 1rem
  margin-md: 1.5rem
  margin-lg: 2rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

## Brand & Style

This design system is engineered for dual-purpose veterinary clinics, specialty care practices, and diversified multi-category digital retail storefronts. It balances clinical operational precision with commercial retail engagement, prioritizing rapid inventory tracking and catalog browsing on mobile viewports.

The visual style blends modern functional minimalism with tactile operational micro-surfaces. Layouts prioritize clean negative space, structural division through soft slate delineations, and targeted vibrant accents. Primary actions and commercial states project clarity and authority, eliminating decorative overhead to highlight catalog assets, batch quantities, pricing tiers, and immediate action buttons.

## Colors

The palette balances authoritative structure with crisp commercial cues:

- **Primary (`#0F172A` - Deep Petroleum Slate):** Anchors high-priority structural items, headers, bottom navigation hubs, and primary checkout or batch actions.
- **Secondary (`#059669` / active `#10B981` - Vibrant Emerald):** Dictates live commercial inventory, active showcase toggles, available consultation slots, and positive metric indicators.
- **Tertiary (`#F59E0B` - Industrial Amber):** Reserved strictly for critical state interventions, low-stock warnings, expiring clinical prescription items, and draft states.
- **Neutral Canvas (`#F8FAFC`, `#F1F5F9`, `#E2E8F0`):** Defines the structural hierarchy. Surfaces sit on `#F8FAFC`, floating cards and drawer panels rest on `#FFFFFF`, and visual delimiters use `#E2E8F0` or `#F1F5F9`.

Use high-contrast slate ink (`#0F172A`) for primary labels and typography, dropping to muted slate (`#64748B`) for secondary descriptors and metadata. Never use pure black (`#000000`) for text or structural borders.

## Typography

Plus Jakarta Sans powers all textual layers. Its geometric structure and balanced aperture provide clinical legibility during high-speed data entry while retaining modern warmth suited for consumer-facing pet care and retail storefronts.

- **Headlines:** Use heavy weights (`700` and `600`) with tightened tracking (`-0.02em`) to ground store totals, category banners, and modal sheet headers.
- **Data & Numeric Values:** Render all product codes, prices, batch identifiers, and stock tallies using medium-to-bold weights with tabular lining figures to ensure vertical alignment across inventory lists.
- **Labels & Micro-indicators:** Utilize uppercase or letter-spaced configurations for variant attributes (e.g., "500G", "PACK X3", "VET-ONLY") at `label-sm` or `label-md`.

## Layout & Spacing

The layout is built around a mobile-first fluid grid optimized for thumb-reach ergonomics and dense inventory management:

- **Mobile Viewports (<640px):** Standard 4-column fluid layout with `1rem` outer margins and `0.75rem` gutters. Product showcases collapse into a dual-column card format (`2-column` grid) or a single-column dense list for back-office catalog modification.
- **Tablet / iPad Viewports (640px - 1024px):** 8-column layout with `1.5rem` margins and `1rem` gutters. Splits screens into interactive split-views (e.g., catalog on the left, instant live edit panel on the right).
- **Desktop & POS Displays (>1024px):** 12-column layout bounded to a max-width container of `1280px` with `2rem` margins, allowing multi-metric dashboards and quick-access POS barcode inputs.

All internal component gaps follow a rigid 4px base multiplier, using `space-xs` (4px) and `space-sm` (8px) for tightly grouped chip clusters and badge tags, and `space-md` (16px) for standard form field stacks.

## Elevation & Depth

Visual hierarchy uses crisp surface contrast backed by soft, diffused slate shadows rather than heavy artificial blur effects:

- **Base Layer (Level 0):** Canvas background `#F8FAFC`. Zero elevation.
- **Structural Cards & Panels (Level 1):** Resting surfaces `#FFFFFF` framed by a 1px border of `#E2E8F0` and an ambient shadow: `box-shadow: 0 1px 3px 0 rgba(15, 23, 42, 0.05), 0 1px 2px -1px rgba(15, 23, 42, 0.05)`.
- **Interactive Hover & Drag Overlays (Level 2):** Floating product cards during touch hold or mouse hover: `box-shadow: 0 10px 15px -3px rgba(15, 23, 42, 0.08), 0 4px 6px -4px rgba(15, 23, 42, 0.04)`.
- **Bottom Action Sheets, Drawers, & Modals (Level 3):** Grounded by a backdrop scrim (`rgba(15, 23, 42, 0.4)`) with elevated containers using: `box-shadow: 0 20px 25px -5px rgba(15, 23, 42, 0.12), 0 8px 10px -6px rgba(15, 23, 42, 0.06)`.

## Shapes

The design system standardizes on a balanced roundedness (Scale 2), providing a tactile, contemporary app feel that maintains high internal space efficiency:

- **Base Containers & Cards:** `0.5rem` (8px) for compact catalog cards; `rounded-lg` (`1rem` / 16px) for full-screen modals, bottom sheets, and checkout modules.
- **Controls & Buttons:** Primary interactive controls sit at `0.5rem` (8px) to establish clean geometric baselines alongside text inputs.
- **Badges, Tags, & Variant Chips:** Fully curved pill shapes (`9999px`) to create clear shape differentiation between actionable form controls and status indicators.

## Components

### Buttons
- **Primary Action:** Solid `#0F172A` background, white label, 44px minimum touch height on mobile. In hover/pressed state, shifts to `#1E293B`.
- **Commercial / Showcase Action:** Solid `#059669` background with white text for "Publicar en Vitrina", "Finalizar Venta", or "Guardar Cambios". Pressed state uses `#047857`.
- **Secondary / Ghost:** 1px border in `#E2E8F0`, `#0F172A` text, transparent background. Active states take `#F1F5F9`.

### Chips & Variant Selectors
- **Unselected Attribute Chip:** White background, `#64748B` text, 1px border in `#E2E8F0`. Padding: 6px 12px.
- **Selected Variant Chip:** `#0F172A` background, white text, zero border offset. 
- **Stock Alert Chip:** Subdued amber background (`#FEF3C7`), `#B45309` text, embedded dot indicator (`#F59E0B`).

### Showcase Toggles (Vitrina / Public Status)
- Track size: 48px width by 26px height.
- Inactive state: `#CBD5E1` track with `#FFFFFF` knob.
- Active "Visible en Vitrina" state: `#10B981` track with high-contrast `#FFFFFF` knob, accompanied by a dynamic label: "En Vitrina" or "Oculto".

### Input Fields
- Resting: `#FFFFFF` fill, 1px `#CBD5E1` border, 12px horizontal padding, 40px height.
- Focused: 1px border `#0F172A`, 3px outward focus ring tinted `#0F172A` at 10% opacity.
- Price/Currency Field: Integrated left prefix tag (`#F1F5F9` background, `#475569` text) seamlessly bounded within the input shell.

### Showcase Product Cards (Mobile Optimized)
- Compact dual-column and full-width list variants.
- Top section: 1:1 aspect ratio media block with a floating top-left stock status badge (`#10B981` or `#F59E0B`) and a top-right quick-toggle switch for showcase activation.
- Content zone: Product name clamped to 2 lines (`body-md`, semi-bold), secondary SKU/Category line (`body-sm`, neutral-muted), and prominent bottom price in `#0F172A` (`headline-sm`).