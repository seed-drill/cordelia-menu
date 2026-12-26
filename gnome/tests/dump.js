// Prints the menu as text, as the Mac app's --dump-menu does, with the
// `cordelia` command that each row runs. It needs gjs and no GNOME Shell.
//
//   gjs -m dump.js --status-file F [--config F] [--home D] [--stored-bytes N] [--now TIME]
//   gjs -m dump.js --add-device --clipboard TEXT --own KEY

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import System from 'system';

import {addDeviceCommand, buildMenu, command, enabled} from '../extension/menuTree.js';
import {isKey, model, parseConfig, shortKey} from '../extension/model.js';

const args = System.programArgs;

/// The first value given for `flag`: a fixture's own arguments come first.
function option(flag) {
    const i = args.indexOf(flag);
    return i >= 0 && i + 1 < args.length ? args[i + 1] : null;
}

function read(path) {
    if (!path || !GLib.file_test(path, GLib.FileTest.EXISTS))
        return null;
    return new TextDecoder().decode(Gio.File.new_for_path(path).load_contents(null)[1]);
}

/// What the Mac dump calls each act.
function name(a) {
    switch (a.type) {
    case 'sync':
    case 'home': return `${a.type} ${a.on ? 'on' : 'off'}`;
    case 'map': return `map ${a.title}${a.under ? ` as ${a.under}` : ''}`;
    case 'stop': return `stop ${a.title}`;
    case 'open': return `open ${a.path}`;
    case 'open-url': return `open-url ${a.url}`;
    default: return a.type;
    }
}

function dump(tree) {
    const flags = ['urgent', 'amber', 'dimmed', 'bubble'].filter(f => tree[f]);
    const out = [`icon: ${[tree.symbol, ...flags].join(' ')}`, `tooltip: ${tree.tooltip}`, ''];
    const walk = (rows, depth) => {
        const pad = '    '.repeat(depth);
        for (const r of rows) {
            if (r.separator) {
                out.push(`${pad}────`);
                continue;
            }
            const tags = [];
            if (r.symbol)
                tags.push(`icon ${r.symbol}${r.tint ? ` ${r.tint}` : ''}`);
            if (r.tone)
                tags.push(r.tone);
            if (!enabled(r))
                tags.push('disabled');
            if (r.act)
                tags.push(`-> ${name(r.act)}`);
            if (r.children?.length)
                tags.push('submenu');
            const tick = r.checked === undefined ? '    ' : r.checked ? '[x] ' : '[ ] ';
            out.push(pad + tick + r.title + (r.subtitle ? `  |  ${r.subtitle}` : '') +
                (tags.length ? `   {${tags.join(', ')}}` : ''));
            const runs = r.act ? command(r.act) : null;
            if (runs)
                out.push(`${pad}        runs: cordelia ${runs.join(' ')}`);
            if (r.act?.type === 'copy') {
                const shown = r.act.text.split(' ').map(w => isKey(w) ? shortKey(w) : w).join(' ');
                out.push(`${pad}        copies: ${shown}`, `${pad}        says: ${r.act.note}`);
            }
            if (r.tip)
                out.push(`${pad}        tip: ${r.tip}`);
            walk(r.children ?? [], depth + 1);
        }
    };
    walk(tree.rows, 0);
    return out.join('\n');
}

if (args.includes('--add-device')) {
    const made = addDeviceCommand(option('--clipboard') ?? '', option('--own') ?? '');
    print(`copies: ${made.command}\nsays: ${made.note}`);
} else {
    const home = option('--home') ?? GLib.get_home_dir();
    const text = read(option('--status-file'));
    if (text === null) {
        printerr('dump.js: give a saved status with --status-file');
        System.exit(2);
    }
    let status = {};
    try {
        status = JSON.parse(text);
    } catch {
        // An answer that is not JSON is no answer, as in the menu.
    }
    const stored = option('--stored-bytes');
    print(dump(buildMenu(model(status, home), {
        config: parseConfig(read(option('--config')), home), home,
        storedBytes: stored === null ? null : Number(stored),
        now: Date.parse(option('--now') ?? '') || Date.now(),
    })));
}
