// The menu as data, built from the model before anything is drawn, as the Mac
// menu's MenuTree.swift builds it, row for row and in its words. extension.js
// draws it and actions.js does what a row asks. Nothing here touches GNOME
// Shell, so the tests read it as text.

import {
    ago, copyable, cut, duration, fileName, isKey, joined, onNever, plain, plural,
    sentence, shellWord, shortKey, shortPath, violations, whole,
} from './model.js';

/// The icon where no sign holds: Cordelia's mark alone.
export const MARK = 'cordelia';

/// The sign shown with the mark: the level where one holds, and the state the
/// node reports where none does. The names of the signs and of the rows'
/// symbols are the Mac menu's. extension.js has the icon theme's name for each.
const SIGNS = {
    red: 'exclamationmark.triangle.fill',
    amber: 'exclamationmark.triangle',
    syncing: 'arrow.triangle.2.circlepath',
    offline: 'icloud.slash',
};

/// The cordelia command that a row runs, for the rows that run exactly one.
/// actions.js runs what this returns and the dump prints it, so the tests
/// cover what a click would execute.
export function command(act) {
    switch (act.type) {
    // Turning sync on again keeps what was set before: the folders that are mapped.
    case 'sync': return act.on ? ['sync', 'claude'] : ['sync', 'off'];
    case 'home': return ['sync', 'home', act.on ? 'on' : 'off'];
    case 'map': return act.args;
    case 'stop': return ['sync', 'unmap', act.target];
    case 'notice-seen': return ['sync', 'status', '--seen'];
    default: return null;
    }
}

/// The add-device command for what the clipboard holds, and what to say of it.
///
/// What the clipboard holds is a key only as a whole: its two ends are
/// trimmed, and nothing in it is joined across a space or a line. This
/// device's own key is not taken for the other's.
export function addDeviceCommand(clipboard, own) {
    const key = clipboard.trim();
    if (isKey(key) && key !== own) {
        const shown = key.length > 22 ? `${key.slice(0, 16)}…${key.slice(-6)}` : key;
        return {
            command: `cordelia add-device ${key} --name <label>`,
            note: `Copied, with the key ${shown} from the clipboard. Put a name in and run it in a terminal.`,
        };
    }
    return {
        command: 'cordelia add-device <key> --name <label>',
        note: 'Copied. Put the key of the other device and a name in, and run it in a terminal.',
    };
}

// ── Rows ─────────────────────────────────────────────────────────────────
//
// A row is {title, subtitle, checked, act, tip, tone, children, symbol, tint},
// or {separator: true}. `tone` is "info" for a line that only informs, "plain"
// for a row that does nothing and is not greyed, "amber" for what to know of,
// and "urgent" for what to act on now.

const LINE = {separator: true};

/// A row that says something and does nothing. A long one is cut, and `full`
/// has the whole of it.
function note(text, tone = 'info') {
    const most = 96;
    const value = cut(text, 100000);
    const title = cut(value, most);
    return title === value ? {title, tone} : {title, tone, full: value, tip: value};
}

export function enabled(row) {
    return Boolean(row.act || row.children?.length);
}

// ── What the rows say ────────────────────────────────────────────────────

/// What a folder that syncs has to say for itself, where it has anything:
/// why it did not sync, or what of it could not.
function folderSays(p) {
    if (p.error)
        return `Error: ${plain(p.error)}`;
    if (p.waiting)
        return 'Waiting for its channel to be fetched from a relay';
    if (p.tooLarge.length === 1)
        return `Too large to sync: ${plain(p.tooLarge[0])}`;
    if (p.tooLarge.length > 1)
        return `${p.tooLarge.length} files too large to sync`;
    if (p.failed > 0)
        return `${plural(p.failed, 'file')} could not be synced`;
    return '';
}

function homeSays(m) {
    const about = 'What Claude remembers outside any project';
    if (!m.home)
        return m.homeAvailable ? 'Your other devices sync it' : about;
    const says = m.homeEntry ? folderSays(m.homeEntry) : '';
    if (says)
        return says;
    if (m.staysHere)
        return 'Stays on this machine';
    return m.homeName !== '~' ? `Syncs as ${plain(m.homeName)}` : about;
}

/// Where a relay stands: whether it is connected, whether it holds the latest
/// change of this person's devices, and what it last refused for room.
function relaySays(r) {
    const says = [];
    if (r.connected)
        says.push(r.secs === null ? 'Connected' : `Connected ${duration(r.secs)}`);
    else
        says.push(r.state ? joined([sentence(r.state), r.error], ': ') : 'Not connected');
    const latest = {
        yes: 'holds the latest change',
        no: 'does not hold the latest change yet',
        unknown: 'has not said whether it holds the latest change',
    }[r.latest];
    return joined([...says, latest, r.noRoom], ' · ');
}

/// A node goes on running the version it was started as until it is restarted.
function versionSays(m) {
    const node = m.nodeVersion ? `The node is version ${plain(m.nodeVersion)} and` : 'The node is older than the command, and';
    return `${node} the command is version ${plain(m.version)}. Restart the node.`;
}

/// How many messages wait for the person, in a few words.
function forYou(n) {
    return n === 1 ? '1 message waits for you' : `${n} messages wait for you`;
}

/// Whether `cordelia stats` may be run: only beside a running node of the
/// command's own version, on a person's device. It opens the database itself.
export function maySize(m) {
    return m.running && m.state !== 'busy' && m.version !== '' && m.nodeVersion === m.version && m.role === 'personal';
}

/// How much memory this device stores, as the first line says it while memory
/// is in step: " (221.2 KB)".
function stored(m, bytes) {
    if (m.state !== 'synced' || bytes === null || !maySize(m))
        return '';
    return bytes > 1048576 ? ` (${(bytes / 1048576).toFixed(1)} MB)` : ` (${(bytes / 1024).toFixed(1)} KB)`;
}

// ── The menu ─────────────────────────────────────────────────────────────

export function buildMenu(m, {config, home, storedBytes = null, now = Date.now()}) {
    const bad = violations(m, config.never, home);
    // The level is the node's. Red is what to act on now: so is its state
    // "attention" where it gives no level, and so is what only this menu
    // knows. Amber is what to know of.
    const red = m.level === 'red' || (m.level === '' && m.state === 'attention') || bad.length > 0;
    const amber = !red && m.level === 'amber';
    const sign = SIGNS[red ? 'red' : amber ? 'amber' : m.state];
    const tree = rows => ({
        symbol: sign ?? MARK,
        urgent: red,
        amber,
        // Nothing is being passed on.
        dimmed: !red && !amber && ['off', 'stopped', 'offline', 'uninitialised'].includes(m.state),
        // Messages wait for the person: only where no other sign shows.
        bubble: m.unreadForYou > 0 && !sign,
        tooltip: joined([joined(['Cordelia', plain(m.summary)], ': '), m.unreadForYou > 0 ? forYou(m.unreadForYou) : ''], '. '),
        rows: [...rows, ...foot(m)],
    });

    if (!m.installed) {
        return tree([
            {title: 'Not set up on this device', tone: 'info'},
            LINE,
            {title: 'Install Cordelia…', act: {type: 'open-url', url: 'https://seeddrill.ai/install'}},
        ]);
    }

    const rows = head(m, {red, amber, storedBytes});
    for (const v of bad)
        rows.push({title: `Never-sync, but syncing: ${v}`, tone: 'urgent'});
    if (config.broken)
        rows.push({title: "menubar.json can't be read: everything counts as never-sync", tone: 'urgent'});
    // A node that runs and was too busy to answer in time: there is nothing to
    // start, and the menu asks again by itself.
    if (m.state === 'busy')
        return tree(rows);
    if (!m.running) {
        rows.push(LINE, {
            title: 'Start Cordelia', act: {type: 'start-node'},
            tip: 'It runs in the background and keeps memory the same on all your computers',
        });
        return tree(rows);
    }

    // You read messages, and mark them read, at a terminal: the click opens
    // one that runs `cordelia msg log`. The menu never runs it itself, and
    // shows no text.
    rows.push(m.unreadForYou > 0
        ? {title: forYou(m.unreadForYou), act: {type: 'read-messages'}, symbol: 'envelope.badge',
            tip: 'Opens a terminal to read them. There you can mark them read.'}
        : {title: 'No new messages', tone: 'plain', symbol: 'envelope'});
    if (m.conflicts.length > 0) {
        const n = m.conflicts.length;
        rows.push({
            title: n === 1 ? '1 Conflict to Merge' : `${n} Conflicts to Merge`, tone: 'urgent',
            children: m.conflicts.map(path => ({
                title: plain(fileName(path)), act: {type: 'open', path},
                tip: 'Two machines edited this at once. Merge it, then delete this file.',
            })),
        });
    }
    const folder = f => folderItem(f, m, config.never, home);
    if (m.noticed)
        rows.push({title: 'Folders Stopped Syncing', children: stoppedRows(m, folder)});

    rows.push(LINE, memoryRow(m, {never: config.never, home, now, folder}));
    if (m.teams.length > 0 || m.otherChannels.length > 0)
        rows.push(LINE, ...channelRows(m, now));
    rows.push(LINE, relayMenu(m));
    if (m.hasPerson || m.deviceKey)
        rows.push(deviceMenu(m));
    return tree(rows);
}

/// What is behind the menu. The versions, of Cordelia and of this menu, are in
/// About Cordelia, and in no row of their own.
function foot(m) {
    const rows = [LINE];
    if (m.installed) {
        rows.push(
            {title: 'Full status in Terminal', act: {type: 'status-in-terminal'},
                tip: 'Opens a terminal that runs cordelia status'},
            {title: 'Show log', act: {type: 'show-log'},
                tip: "Opens a terminal with the last lines of the node's log, and each new one"},
            {title: 'Refresh', act: {type: 'refresh'}, tip: 'Asks the node again now'});
    }
    rows.push({title: 'About Cordelia', act: {type: 'about'}});
    return rows;
}

/// The answer in one line, with a dot of the level's colour. Where anything
/// holds, each is listed in its place, red first, as the node says it. Then
/// what only other people can end, with no level and so no colour.
function head(m, {red, amber, storedBytes}) {
    const rows = [];
    if (m.holds.length === 0) {
        const calm = m.state === 'synced' && !red && !amber;
        rows.push({
            ...note((calm ? 'Everything is in sync' : sentence(m.summary || m.state)) + stored(m, storedBytes)),
            symbol: 'circle.fill',
            tint: red ? 'red' : amber ? 'orange' : calm ? 'green' : 'grey',
        });
    }
    for (const h of m.holds) {
        const urgent = h.level === 'red';
        rows.push({...note(sentence(h.says), urgent ? 'urgent' : 'amber'), symbol: 'circle.fill', tint: urgent ? 'red' : 'orange'});
    }
    rows.push(...m.notes.map(n => note(sentence(n))));
    if (m.otherVersion) {
        rows.push(note(versionSays(m), 'urgent'));
        rows.push(note('Until then, the node refuses changes. You can still turn sync off.'));
    }
    return rows;
}

/// A folder that does not sync, as the node lists it. It can be turned on
/// only where the node says `cordelia sync map` would sync that folder. Where
/// it needs a name from a person, a click copies the command. Otherwise it
/// shows the node's reason, and nothing to click.
function folderItem(f, m, never, home) {
    // A long path is cut in the middle, and the whole of it is in the tip.
    const long = f.title.length > 56;
    const title = long ? `${f.title.slice(0, 26)}…${f.title.slice(-28)}` : f.title;
    const tip = long ? f.title : undefined;
    const subtitle = f.detail || undefined;
    if (onNever(never, {name: f.under, cwd: f.cwd, home}))
        return {title, subtitle: 'On your never-sync list', tip, tone: 'info'};
    if (f.args && m.syncOn) {
        return {
            title, subtitle, tip: joined(['Asks first.', tip], ' '),
            act: {type: 'map', args: f.args, cwd: f.cwd, under: f.under, title: f.title},
        };
    }
    if (f.command) {
        return {
            title, subtitle, tip: joined(['Click to copy the command. Run it in a terminal.', tip], ' '),
            act: {type: 'copy', text: f.command, note: 'Copied. Put a name in and run it in a terminal.'},
        };
    }
    return {title, subtitle, tip, tone: 'info'};
}

/// The folders that stopped syncing when only mapped folders came to sync.
function stoppedRows(m, folder) {
    const rows = [];
    if (m.stoppedSyncing.length > 0) {
        rows.push(note(`${m.noticeDay ? `Since ${plain(m.noticeDay)} only` : 'Only'} mapped folders sync.`));
        rows.push(note('These synced before. Turn on the ones you want to keep.'));
    } else if (m.noticeNotKnown) {
        rows.push(note('Folders stopped syncing: only mapped folders sync now.'));
    } else {
        rows.push(note('Every folder that stopped syncing is mapped again.'));
    }
    if (m.noticeNotKnown)
        rows.push(note('Not all that stopped is known.'));
    if (m.stoppedSyncing.length > 0 && !m.syncOn)
        rows.push(note('Turn sync on to map one.'));
    rows.push(...m.stoppedSyncing.map(folder), LINE,
        {title: 'I Have Seen This', act: {type: 'notice-seen'}, tip: 'Puts this notice away'});
    return rows;
}

/// Memory: when it last changed, the switch, home memory, each folder, what
/// waits to be sent, and the folders found that do not sync. The title is red
/// when any folder has an error, so a fault is not hidden.
function memoryRow(m, {never, home, now, folder}) {
    const rows = [];
    const changed = ago(m.lastChangeAt, now);
    if (changed)
        rows.push(note(`Last change ${changed}`));
    rows.push({
        title: 'Sync Memory on This Device', checked: m.syncOn, act: {type: 'sync', on: !m.syncOn},
        tip: m.syncOn ? 'Click to stop syncing memory on this device' : "Click to sync Claude Code's memory",
    });
    const symbol = 'arrow.triangle.2.circlepath';
    if (!m.syncOn)
        return {title: 'Memory does not sync on this device', children: rows, symbol};

    rows.push(LINE);
    if (m.staysHere && m.projects.length > 0)
        rows.push(note('This device sends nothing. These stay on this machine.'));
    if (m.projects.length === 0 && !m.home)
        rows.push({title: 'Nothing syncs yet', tone: 'info'});
    if (m.home) {
        rows.push({
            title: 'Home Memory', checked: true, act: {type: 'home', on: false},
            tip: `${whole(homeSays(m))} Click to stop syncing it here.`,
            tone: m.homeEntry?.error ? 'urgent' : undefined,
        });
    } else if (!onNever(never, {name: '~', home})) {
        rows.push({
            title: 'Home Memory', checked: false, act: {type: 'home', on: true},
            tip: `${whole(homeSays(m))} Click to sync it. Asks first.`,
        });
    }
    for (const p of m.projects) {
        const title = plain(p.cwd ? shortPath(p.cwd, home) : p.name);
        const how = folderSays(p) || `${m.staysHere ? 'Mapped as' : 'Syncs as'} ${plain(p.name)}`;
        const mapped = m.mappings.findLast(r => r.name === p.name)?.folder;
        rows.push({
            title, checked: true, act: {type: 'stop', target: mapped || p.name, title},
            tip: `${whole(how)} Click to stop syncing it here.`,
            tone: p.error ? 'urgent' : undefined,
        });
    }
    if (m.waiting > 0)
        rows.push({title: `Waiting to send: ${m.waiting}`, tone: 'info'});
    const more = otherFolders(m, {never, home, folder});
    if (more)
        rows.push(LINE, more);

    const syncing = m.projects.length + (m.home ? 1 : 0);
    const fault = m.projects.some(p => p.error) || Boolean(m.homeEntry?.error);
    return {
        title: syncing === 0 ? 'No folder syncs yet' : `Memory syncs for ${plural(syncing, 'folder')}`,
        tone: fault ? 'urgent' : undefined, children: rows, symbol,
    };
}

/// What could sync and does not: found here, and on the other devices. What
/// is on the never-sync list is not offered, and not named.
function otherFolders(m, {never, home, folder}) {
    const visible = m.found.filter(f => !onNever(never, {name: f.under, cwd: f.cwd, home}));
    const hidden = m.found.length - visible.length;
    const listed = visible.map(folder);
    if (listed.length === 0 && m.elsewhere.length === 0)
        return null;
    const groups = [listed.filter(r => r.act)];
    if (m.elsewhere.length > 0) {
        groups.push([{title: 'On Your Other Devices', tone: 'info'}, ...m.elsewhere.map(n => !copyable(n)
            ? {title: plain(n), subtitle: 'This name cannot be copied safely', tone: 'info'}
            : {
                title: plain(n), tip: 'Click to copy the command to sync it to a folder here',
                act: {
                    type: 'copy', text: `cordelia sync map <folder> ${shellWord(n)}`,
                    note: 'Copied. Put the folder in and run it in a terminal.',
                },
            })]);
    }
    const reasons = listed.filter(r => !r.act);
    if (reasons.length > 0)
        groups.push([{title: `Found Here, Cannot Be Mapped: ${reasons.length}`, children: reasons}]);
    if (hidden > 0)
        groups.push([{title: `${hidden} on your never-sync list, not shown`, tone: 'info'}]);
    return {
        title: m.found.length === 0 ? 'Sync Another Folder' : `${plural(m.found.length, 'other folder')} not syncing`,
        children: groups.filter(g => g.length > 0).flatMap((g, i) => i === 0 ? g : [LINE, ...g]),
    };
}

/// One row for each team channel, with its members and what the node says of
/// it. Nothing in it is clicked: what changes a channel is run at a terminal.
function channelRows(m, now) {
    const symbol = 'person.2.fill';
    const rows = m.teams.map(t => {
        const joining = t.members.filter(d => d.isIn === false).length;
        const title = joined([plain(fileName(t.name)), plural(t.members.length, 'device'),
            joining > 0 ? `${joining} still joining` : ''], '  ·  ');
        const members = t.members.map(d => ({
            title: (d.label || shortKey(d.key)) + (d.key && d.key === m.deviceKey ? '  (this device)' : ''),
            subtitle: d.isIn === false ? 'not in yet' : undefined,
            checked: d.isIn === true ? true : undefined, tone: 'plain',
        }));
        if (members.length === 0)
            members.push(note('No member listed yet'));
        const fetched = ago(t.fetched, now);
        const says = t.lines.map(l => note(l.says, l.amber ? 'amber' : 'info'));
        if (fetched)
            says.push(note(`Member list from your clone, last pulled ${fetched}`));
        return {
            title: cut(title, 96), tone: t.lines.some(l => l.amber) ? 'amber' : undefined, symbol,
            children: says.length > 0 ? [...members, LINE, ...says] : members,
        };
    });
    return [...rows, ...m.otherChannels.map(c => ({title: plain(fileName(c)), tone: 'plain', symbol}))];
}

function relayMenu(m) {
    const up = m.relays.filter(r => r.connected).length;
    const children = m.relays.map(r => ({
        title: plain(r.name) || 'A relay', subtitle: relaySays(r), tone: r.connected ? 'plain' : 'urgent',
    }));
    if (m.noRelay)
        children.unshift(note('No relay connected. Changes wait here until one is.'));
    const all = up > 0 && up === m.relays.length;
    return {
        title: up === 0 ? 'Not connected' : all ? 'Connected' : `Connected to ${up} of ${m.relays.length} relays`,
        tone: all ? undefined : 'urgent', children,
    };
}

/// This person's devices. Only this device's own row can be clicked: it copies
/// its key. A device is removed only at a terminal, and the menu offers no row
/// that looks as if it removed one.
function deviceMenu(m) {
    const rows = [];
    const copyKey = {act: {type: 'copy-key'}, tip: "Click to copy this device's key"};
    const nameOf = d => d.label || shortKey(d.key);
    const item = d => {
        const subtitle = joined([d.words, d.left ? 'has left' : '', d.note], ' · ') || undefined;
        return d.thisDevice ? {title: `${nameOf(d)}  (this device)`, subtitle, ...copyKey}
            : {title: nameOf(d), subtitle, tone: 'plain'};
    };
    // No recovery phrase yet: nothing syncs, and there are three ways on, as
    // the node names them. Each is run at a terminal, so each is a command to
    // copy. The third is for a person who has lost every device: a new phrase
    // made first would be in the way of the recovery.
    if (m.noPhrase) {
        const way = (text, subtitle, says) =>
            ({title: text, subtitle, act: {type: 'copy', text, note: says}, tip: 'Click to copy the command'});
        rows.push(
            note(`${sentence(m.personShort || m.summary)}. Memory stays on this machine.`),
            note('To go on, run one of these in a terminal:'),
            way('cordelia phrase', 'Only if you have never made a phrase', 'Copied. Run it in a terminal.'),
            way('cordelia accept <key>', 'After add-device on a machine that has the phrase',
                'Copied. Put in the key that add-device printed, and run it in a terminal.'),
            way('cordelia recover', 'If you lost every device. Do not make a new phrase.',
                'Copied. Run it in a terminal. It asks for your twelve words.'));
    }
    if (m.deviceKey && (m.noPhrase || !m.hasPerson)) {
        rows.push({title: "This Device's Key", ...copyKey,
            subtitle: shortKey(m.deviceKey) + (m.noPhrase ? ' · for add-device there' : '')});
    }
    if (m.cannotGoOn)
        rows.push(note(m.cannotGoOn, 'urgent'));
    rows.push(...m.devices.map(item));
    if (m.added.length > 0) {
        rows.push({title: 'Added Since the Last Change', tone: 'info'});
        for (const d of m.added) {
            rows.push(item(d));
            if (!d.counted)
                rows.push(note(whole(joined(['Not counted', d.whyNot], ': '))));
        }
    }
    // What this device has to tell its person. It is cleared at a terminal,
    // which asks of each.
    if (m.notices.length > 0) {
        rows.push(LINE, ...m.notices.map(n => note(whole(n), 'amber')), {
            title: 'Clear These Notices', subtitle: 'Click to copy the command. Run it in a terminal.',
            act: {type: 'copy', text: 'cordelia devices --clear', note: 'Copied. Run it in a terminal.'},
        });
    }
    if (m.mayAdd) {
        rows.push(LINE, {
            title: 'Add a Device', subtitle: "Copy the new machine's key first, then click here",
            act: {type: 'copy-add-device', own: m.deviceKey},
            tip: 'The menu copies the command and runs nothing. Run it in a terminal.',
        });
    }
    const all = [...m.devices, ...m.added];
    if (m.noPhrase || all.length === 0)
        return {title: 'Your Devices', children: rows};
    const mine = all.find(d => d.thisDevice);
    const others = all.filter(d => !d.thisDevice && !d.left).map(nameOf);
    return {
        title: cut(`${mine ? nameOf(mine) : 'This device'}  ·  ${others.length > 0 ? `also on ${others.join(', ')}` : 'your only device so far'}`, 96),
        children: rows,
    };
}
