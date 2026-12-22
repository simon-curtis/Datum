# Design

Guidelines for laying out Datum's panels, tabs and tool windows. A layout is done when it meets every guideline here.

## Layouts

### Resizable panes
Two panes sharing a panel, tab or tool window form a **split**: the user drags the line between them, and every pane around it stays usable at each size the drag allows.

- Build the pair with `split_view` and a `Split` (`src/datum/splits.low`), which draw through `islands.split`, naming its size until dragged and a least that keeps each pane's controls in view. A pane that sizes its own content, as the scratch pad and the Changes tab do, takes `split_handle` and `split_tracked` instead.
- Keep fixed-height parts (headers, toolbars, message boxes, banners) outside the split, so the split divides only what scrolls or grows.
- Fixed sizes belong to controls, table columns, dialogs and popover cards; a pane beside another pane takes its size from a split.
- The neighbours give way gracefully: long text ellipsizes, lists and forms scroll, and toolbar controls drop their labels as the editor's do through `toolbar_modes`.
- Done when every line between panes has a handle, dragging each handle to both limits and narrowing the window leaves every control in both panes visible and reachable, and a test drags each split and checks its size on screen and in `appearance.json`.
