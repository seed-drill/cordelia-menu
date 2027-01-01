// Cordelia's mark in the top bar: a ring, and the dot that keeps it, as the
// Mac menu's Mark.swift draws it. On the ring there is nothing for the person
// to do. In the middle there is something for them, and its colour says how
// soon. Nothing here touches GNOME Shell.

const RADIUS = 11;
/// Where the dot rests on the ring, in degrees anticlockwise from the right.
const REST = 40;
/// How far the ring is open on each side of the dot, in degrees.
const OPEN = 36;
/// The ring's width and the dot's radius on the 32-unit grid. Heavier than the
/// mark itself, to sit with the bar's other icons.
const LINE = 3.2;
const DOT = 3.9;

/// What the mark shows, from the menu tree.
export function markState(tree) {
    if (tree.urgent)
        return 'red';
    if (tree.amber)
        return 'amber';
    if (tree.bubble)
        return 'message';
    if (tree.symbol === 'arrow.triangle.2.circlepath')
        return 'syncing';
    if (tree.symbol === 'icloud.slash')
        return 'offline';
    return tree.dimmed ? 'stopped' : 'synced';
}

/// The mark as an SVG. `ring` is the bar's own colour as {red, green, blue},
/// each 0 to 255. While memory syncs the dot stands further round the ring: it
/// does not move, so that the shell has nothing to draw.
export function markSvg(state, ring) {
    const bar = `#${[ring.red, ring.green, ring.blue].map(v => v.toString(16).padStart(2, '0')).join('')}`;
    // Light text is on a dark bar. The accent is too light for a light one.
    const dark = ring.red + ring.green + ring.blue > 382;
    const colour = {red: '#e5484d', amber: '#e07c24'}[state] ?? (dark ? '#1dd3b0' : '#0f8f7a');
    const at = degrees => {
        const a = degrees * Math.PI / 180;
        return {x: (16 + Math.cos(a) * RADIUS).toFixed(3), y: (16 - Math.sin(a) * RADIUS).toFixed(3)};
    };
    const rest = state === 'syncing' ? REST + 130 : REST;
    const [from, to, on] = [at(rest + OPEN), at(rest - OPEN), at(rest)];
    const edge = LINE * 0.55;
    let dot = `<circle cx="${on.x}" cy="${on.y}" r="${DOT}" fill="${colour}"/>`;
    if (['message', 'amber', 'red'].includes(state))
        dot = `<circle cx="16" cy="16" r="${(DOT * 1.2).toFixed(2)}" fill="${colour}"/>`;
    else if (['offline', 'stopped'].includes(state))
        dot = `<circle cx="${on.x}" cy="${on.y}" r="${(DOT - edge / 2).toFixed(2)}" fill="none" stroke="${bar}" stroke-width="${edge.toFixed(2)}"/>`;
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0.8 0.8 30.4 30.4" width="32" height="32">' +
        `<path d="M${from.x} ${from.y} A${RADIUS} ${RADIUS} 0 1 0 ${to.x} ${to.y}" fill="none" stroke="${bar}" ` +
        `stroke-width="${LINE}" stroke-linecap="round"/>${dot}</svg>`;
}
